pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Caelestia
import Caelestia.Config
import qs.services
import "../widgets/WidgetRegistry.js" as Registry
import "LayoutDrop.js" as LayoutDrop
import "LayoutSchema.js" as LayoutSchema

// Arranging the widgets: what is on the screen, what is being dragged and what is selected.
// The canvas draws it and passes the mouse on; SurfaceLayout checks, saves and remembers.
//
// While something is dragged the layout does not change. The frames are only shifted
// (LayoutDrop.arrange works out how far) and the layout is written once, at the end.
//
// A provider is a function returning one target object in screen coordinates
// (shape documented in LayoutDrop.js). Hosts register a provider so the editor
// never reaches into a host's internal children; registering the same key
// again replaces it.
Singleton {
    id: root

    property bool active: false
    property string screenName: ""
    property real screenWidth: 0
    property real screenHeight: 0

    // Targets of the focused screen only, refreshed when the editor is active.
    property var targets: []

    property string message: ""
    readonly property bool messageVisible: message.length > 0

    signal entered()
    signal left()
    // Shortcuts.qml opens the window: this file must not know Settings
    signal settingsRequested(place: string)

    // The clicked widget, whose card is open. Found anew after every change.
    property string selected: ""
    readonly property var selection: {
        const ref = selected ? findInstance(selected) : null;
        const rect = ref ? rectOf(selected) : null;
        return ref && rect ? { ref: ref, rect: rect, meta: Registry.get(ref.type) } : null;
    }

    // Everything that is in use, and what can still be added: most widgets exist once
    readonly property var placedWidgets: {
        const out = [];
        for (const surface of SurfaceLayout.layout.surfaces) {
            const lists = surface.kind === "frame" ? [surface.regions.start, surface.regions.center, surface.regions.end] : [surface.items];
            for (const item of surface.enabled === false ? [] : [].concat(...lists))
                if (item.enabled !== false)
                    out.push({ instance: item.instance, meta: Registry.get(item.type) });
        }
        return out.filter(w => w.meta);
    }
    readonly property var addableWidgets: {
        const placed = LayoutSchema.placedTypes(SurfaceLayout.layout);
        return Registry.registry().filter(w => !w.allowHelpers && !(w.singleton && placed.includes(w.id)));
    }

    // The edge for a new panel: at the bottom, or at the top when the bar is there
    readonly property string freeEdge: GlobalConfig.bar.positioningEdge === 3 ? "top" : "bottom"

    function metaOf(type: string): var {
        return Registry.get(type);
    }

    // The panel with all widgets, told by itself. What is dropped there is removed.
    property var panelRect: ({ x: 0, y: 0, w: 0, h: 0 })

    property var surfaceProviders: []
    property var windowProviders: []

    // Window geometry is the one thing a widget host cannot know: the
    // compositor places the toplevel. Keyed by surface id, in screen
    // coordinates (hyprctl's global `at` minus the monitor origin).
    property var windowGeometry: ({})

    // What is held: a widget (`ref`) or a kind from the panel (`type`). `x`, `y`, `w` and `h`
    // are its picture on the screen, `item` the frame it was taken from.
    property var held: null
    readonly property bool dragging: held !== null && moved
    // A press becomes a drag when the mouse moves; otherwise it is a click
    property bool moved
    property var pressPoint: ({ x: 0, y: 0 })
    property point pointer
    readonly property real heldX: settling ? landing.x : pointer.x - (held?.gripX ?? 0)
    readonly property real heldY: settling ? landing.y : pointer.y - (held?.gripY ?? 0)

    property var action: ({ kind: "none" })
    property var slot: null // The free place it would take
    // The positions when the drag began. Everything is worked out from them, see LayoutDrop.arrange.
    property var dragTargets: []

    // Let go: the picture glides to its place, and only then the layout is written
    property bool settling
    property var landing: ({ x: 0, y: 0 })
    readonly property int settleTime: Tokens.anim.durations.small

    Timer {
        id: settleTimer

        interval: root.settleTime
        onTriggered: root.finish()
    }

    // Where a placed widget is on the screen now
    function rectOf(instance: string): var {
        const targets = root.targets || [];
        for (var i = 0; i < targets.length; i++) {
            const target = targets[i];
            const items = target.items || [];
            for (var j = 0; j < items.length; j++) {
                const item = items[j];
                if (item.instance === instance) {
                    return {
                        x: item.x,
                        y: item.y,
                        w: item.w,
                        h: item.h,
                        horizontal: (target.orientation || "vertical") === "horizontal",
                        surfaceId: target.surfaceId,
                        region: target.region || "",
                        frame: item.frame,
                        pictured: target.pictured === true
                    };
                }
            }
        }
        return null;
    }

    // Sizes change by themselves (the time, the tray)
    Timer {
        interval: 250
        repeat: true
        running: root.active && !root.held
        onTriggered: {
            root.pollWindows();
            root.refreshTargets();
        }
    }

    Process {
        id: clientsProc

        command: ["hyprctl", "clients", "-j"]

        stdout: StdioCollector {
            onStreamFinished: root.readClients(text)
        }
    }

    Timer {
        id: messageTimer

        interval: 3000
        onTriggered: root.message = ""
    }

    function showMessage(text: string): void {
        root.message = text;
        messageTimer.restart();
    }

    // ── Lifecycle ────────────────────────────────────────────────────────────
    function enter(): string {
        if (root.active)
            return "ok";

        const monitor = Hypr.focusedMonitor;
        if (!monitor) {
            root.showMessage(qsTr("No focused screen"));
            return "no-screen";
        }

        if (Hypr.hasFullscreen(Hypr.focusedWorkspace)) {
            // A toast: the canvas with its own messages is not open yet
            Toaster.toast(qsTr("Cannot arrange widgets now"), qsTr("Leave fullscreen first"), "fullscreen_exit");
            return "fullscreen";
        }

        // Drawers would swallow the pointer and paint over the desktop; close
        // them without touching the popover's persisted placement.
        const visibilities = Visibilities.getForActive();
        if (visibilities) {
            visibilities.launcher = false;
            visibilities.dashboard = false;
            visibilities.sidebar = false;
            visibilities.utilities = false;
            visibilities.session = false;
            visibilities.osd = false;
            visibilities.workspaceOverview = false;
        }
        SurfaceLayout.popover("", "");

        root.screenName = monitor.name;
        Hyprland.refreshMonitors(); // No event tells of the space beside the bar, which panels need
        // Hyprland gives real pixels, before scaling and turning the screen
        const scale = monitor.scale > 0 ? monitor.scale : 1;
        const turned = (monitor.lastIpcObject?.transform ?? 0) % 2 === 1;
        root.screenWidth = (turned ? monitor.height : monitor.width) / scale;
        root.screenHeight = (turned ? monitor.width : monitor.height) / scale;
        root.active = true;
        root.refreshTargets();
        root.entered();
        return "ok";
    }

    function leave(): void {
        if (!root.active)
            return;
        root.cancelDrag();
        root.active = false;
        root.selected = "";
        root.targets = [];
        root.screenName = "";
        root.message = "";
        root.left();
    }

    function toggle(): string {
        if (root.active) {
            root.leave();
            return "ok";
        }
        return root.enter();
    }

    // ── Provider registry ────────────────────────────────────────────────────
    // With an owner, only that one can take its entry back: when the bar is made again,
    // the old one goes after the new one has come.
    function registerSurface(key: string, screenName: string, provider: var, owner: var): void {
        const next = [];
        for (var i = 0; i < root.surfaceProviders.length; i++) {
            if (root.surfaceProviders[i].key !== key)
                next.push(root.surfaceProviders[i]);
        }
        next.push({ key: key, screenName: screenName, provider: provider, owner: owner });
        root.surfaceProviders = next;
        if (root.active)
            root.refreshTargets();
    }

    function unregisterSurface(key: string, owner: var): void {
        const next = [];
        for (var i = 0; i < root.surfaceProviders.length; i++) {
            if (root.surfaceProviders[i].key !== key || root.surfaceProviders[i].owner !== owner)
                next.push(root.surfaceProviders[i]);
        }
        root.surfaceProviders = next;
    }

    function registerWindow(surfaceId: string, screenName: string, provider: var): void {
        const next = [];
        for (var i = 0; i < root.windowProviders.length; i++) {
            if (root.windowProviders[i].surfaceId !== surfaceId)
                next.push(root.windowProviders[i]);
        }
        next.push({ surfaceId: surfaceId, screenName: screenName, provider: provider });
        root.windowProviders = next;
        if (root.active)
            root.refreshTargets();
    }

    function unregisterWindow(surfaceId: string): void {
        const next = [];
        for (var i = 0; i < root.windowProviders.length; i++) {
            if (root.windowProviders[i].surfaceId !== surfaceId)
                next.push(root.windowProviders[i]);
        }
        root.windowProviders = next;
    }

    // ── Window geometry ──────────────────────────────────────────────────────
    function pollWindows(): void {
        if (!root.active || clientsProc.running || !root.windowProviders.some(w => w.screenName === root.screenName))
            return;
        clientsProc.running = true;
    }

    // Parse `hyprctl clients -j` and keep the window surfaces on this screen.
    // A failed read keeps the previous geometry rather than dropping every
    // window target for a frame.
    function readClients(raw: string): void {
        const monitor = Hypr.focusedMonitor;
        const originX = monitor ? monitor.x : 0;
        const originY = monitor ? monitor.y : 0;
        const next = {};
        try {
            const clients = JSON.parse(raw);
            for (var i = 0; i < clients.length; i++) {
                const client = clients[i] || {};
                const title = client.title || "";
                if (!title.startsWith("caelestia-window:"))
                    continue;
                const id = title.slice("caelestia-window:".length);
                next[id] = {
                    x: (client.at?.[0] ?? 0) - originX,
                    y: (client.at?.[1] ?? 0) - originY,
                    w: client.size?.[0] ?? 0,
                    h: client.size?.[1] ?? 0,
                    focusHistoryID: typeof client.focusHistoryID === "number" ? client.focusHistoryID : Infinity
                };
            }
        } catch (e) {
            return;
        }
        root.windowGeometry = next;
        root.refreshTargets();
    }

    // Merge a window provider's local layout with the compositor geometry.
    // A window with no geometry yet is skipped, never drawn at the origin.
    function windowTarget(entry): var {
        const local = entry.provider();
        if (!local)
            return null;
        const geometry = root.windowGeometry[entry.surfaceId];
        if (!geometry)
            return null;
        const items = [];
        const source = local.items || [];
        for (var i = 0; i < source.length; i++) {
            const item = source[i];
            items.push({
                instance: item.instance,
                type: item.type,
                x: geometry.x + item.x,
                y: geometry.y + item.y,
                w: item.w,
                h: item.h,
                rawIndex: item.rawIndex,
                frame: item.frame
            });
        }
        return {
            surfaceId: local.surfaceId,
            region: "",
            kind: "window",
            orientation: local.orientation,
            x: geometry.x,
            y: geometry.y,
            w: geometry.w,
            h: geometry.h,
            focusHistoryID: geometry.focusHistoryID,
            rawCount: local.rawCount,
            items: items
        };
    }

    // ── Targets ──────────────────────────────────────────────────────────────
    // The widgets of a host, with positions from the corner of its window (or from `x`, `y`).
    // The frame itself comes along, to be shifted and pictured.
    function itemsOf(host: var, x: real, y: real): var {
        const stored = host.items || [];
        return (host.frames || []).filter(f => f?.item).map((frame, i) => {
            const p = frame.mapToItem(null, 0, 0);
            const at = stored.findIndex(s => s?.instance === frame.item.instance);
            return {
                instance: frame.item.instance,
                type: frame.entryId,
                x: x + p.x,
                y: y + p.y,
                w: frame.width,
                h: frame.height,
                rawIndex: at < 0 ? i : at,
                frame: frame
            };
        });
    }

    // One frame-region target. Returns null on another screen so a provider
    // registered by a non-focused monitor contributes nothing.
    function regionTarget(screenName: string, region: string, host): var {
        if (!host || screenName !== root.screenName)
            return null;
        const origin = host.mapToItem(null, 0, 0);
        return {
            surfaceId: "shell",
            region: region,
            kind: "frame",
            orientation: host.orientation || "vertical",
            x: origin.x,
            y: origin.y,
            w: host.width,
            h: host.height,
            pictured: true, // In the canvas' own window, so it can show the widget itself
            rawCount: (host.items || []).length,
            items: root.itemsOf(host, 0, 0)
        };
    }

    function refreshTargets(): void {
        if (!root.active) {
            if (root.targets.length > 0)
                root.targets = [];
            return;
        }
        if (root.held) // The positions at the start count
            return;
        const out = [];
        for (var i = 0; i < root.surfaceProviders.length; i++) {
            const entry = root.surfaceProviders[i];
            if (entry.screenName && entry.screenName !== root.screenName)
                continue;
            const target = entry.provider();
            if (target)
                out.push(target);
        }
        for (var w = 0; w < root.windowProviders.length; w++) {
            const win = root.windowProviders[w];
            if (win.screenName && win.screenName !== root.screenName)
                continue;
            const target = root.windowTarget(win);
            if (target)
                out.push(target);
        }
        // The same again would only make everything that shows it work
        if (root.plain(out) !== root.plain(root.targets) || out.some((t, i) => t.items.some((item, j) => item.frame !== root.targets[i].items[j].frame)))
            root.targets = out;
    }

    function plain(targets: var): string {
        return JSON.stringify(targets, (key, value) => key === "frame" ? undefined : value);
    }

    function targetsJson(): string {
        return root.plain(root.targets);
    }

    // ── Drop glue ────────────────────────────────────────────────────────────
    // A `ref` identifies a placed widget: `{surfaceId, region, instance}`.
    // Tokens are what IPC and the canvas carry: an instance if one exists,
    // otherwise a widget type (a palette chip or a fresh drop).
    function findInstance(token: string): var {
        if (!token)
            return null;
        const surfaces = SurfaceLayout.layout.surfaces || [];
        for (var i = 0; i < surfaces.length; i++) {
            const surface = surfaces[i];
            const regions = surface.kind === "frame" ? ["start", "center", "end"] : [""];
            for (var r = 0; r < regions.length; r++) {
                const list = surface.kind === "frame" ? (surface.regions?.[regions[r]] || []) : (surface.items || []);
                for (var j = 0; j < list.length; j++) {
                    if (list[j].instance === token) {
                        return {
                            surfaceId: surface.id,
                            region: surface.kind === "frame" ? regions[r] : "",
                            instance: token,
                            type: list[j].type || "",
                            options: list[j].options || {}
                        };
                    }
                }
            }
        }
        return null;
    }

    // The whole strip of the bar, from one end of the screen to the other, so the empty
    // stretches between its parts count as the bar too.
    // A little wider than the bar: a hand is not that steady.
    function dockRectFor(list): var {
        const beside = 28;
        var left = Infinity;
        var top = Infinity;
        var right = -Infinity;
        var bottom = -Infinity;
        const targets = list || [];
        for (var i = 0; i < targets.length; i++) {
            const target = targets[i];
            if (!target || target.kind !== "frame")
                continue;
            left = Math.min(left, target.x);
            top = Math.min(top, target.y);
            right = Math.max(right, target.x + target.w);
            bottom = Math.max(bottom, target.y + target.h);
        }
        if (left === Infinity)
            return null;
        const horizontal = targets.some(t => t && t.kind === "frame" && t.orientation === "horizontal");
        if (!horizontal)
            return { x: left - beside, y: 0, w: right - left + beside * 2, h: root.screenHeight };
        return { x: 0, y: top - beside, w: root.screenWidth, h: bottom - top + beside * 2 };
    }

    // What letting go at this point would do, see LayoutDrop.resolveDrop
    function actionFor(point: var, ref: var, type: string, box: var, targets: var): var {
        return LayoutDrop.resolveDrop(targets, point, {
            ref: ref,
            type: type,
            box: box,
            dock: root.dockRectFor(targets),
            panel: root.panelRect
        });
    }

    // The only writer the editor has: map an action to a schema mutator, then
    // hand the whole layout to commit so validation and history stay in one
    // place. A refusal is shown inline, never silently dropped.
    function applyAction(action): bool {
        if (!action || !action.kind)
            return false;
        const base = SurfaceLayout.layout;
        var next = null;

        if (action.kind === "remove") {
            if (!action.ref)
                return false;
            next = LayoutSchema.removeWidget(base, action.ref);
        } else if (action.kind === "move") {
            if (!action.ref || !action.target)
                return false;
            next = LayoutSchema.moveWidget(base, action.ref, action.target);
        } else if (action.kind === "add") {
            if (!action.type || !action.target)
                return false;
            next = LayoutSchema.addWidget(base, action.type, action.target);
        } else if (action.kind === "create-panel" || action.kind === "create-window") {
            const kind = action.kind === "create-panel" ? "panel" : "window";
            const target = { create: kind, screen: root.screenName || "*" };
            if (kind === "panel") {
                target.slot = action.slot || "top";
                target.mount = SurfaceLayout.mountForSlot(target.slot);
            }
            if (action.ref) {
                const taken = LayoutSchema.takeWidget(base, action.ref);
                if (!taken.item)
                    return false;
                next = LayoutSchema.insertWidget(taken.layout, taken.item, target);
            } else if (action.type) {
                next = LayoutSchema.addWidget(base, action.type, target);
            } else {
                return false;
            }
        } else {
            return false;
        }

        if (!next)
            return false;
        if (!SurfaceLayout.commit(next)) {
            root.showMessage(SurfaceLayout.lastError);
            return false;
        }
        root.settleTargets();
        return true;
    }

    // `no-target` is distinct from `refused`: with the editor closed a drop is
    // not an error, it just has nowhere to land.
    function dropToken(token: string, point): string {
        if (!root.active)
            return "no-target";
        const ref = root.findInstance(token);
        const action = root.actionFor(point || { x: 0, y: 0 }, ref, ref ? "" : token, null, root.targets);
        if (!action || action.kind === "none")
            return "refused";
        if (!root.applyAction(action))
            return "refused";
        return action.kind === "remove" ? "removed" : "ok";
    }

    // The rows are laid out before the next picture, so look then
    function settleTargets(): void {
        layoutTimer.restart();
    }

    Timer {
        id: layoutTimer

        interval: 32
        onTriggered: root.refreshTargets()
    }

    // ── Drag session ─────────────────────────────────────────────────────────
    // `what` is { instance } for a widget on the screen or { type, w, h } for one from the panel
    function beginDrag(what: var, point: var): void {
        root.finish(); // The last one may still be gliding
        root.refreshTargets();
        const ref = what.instance ? root.findInstance(what.instance) : null;
        const rect = ref ? root.rectOf(what.instance) : null;
        if (what.instance && !rect)
            return;
        root.dragTargets = root.targets;
        root.pressPoint = point;
        root.pointer = Qt.point(point.x, point.y);
        root.moved = false;
        root.settling = false;
        root.action = { kind: "none" };
        root.slot = null;
        root.held = rect ? {
            ref: ref, type: ref.type, x: rect.x, y: rect.y, w: rect.w, h: rect.h,
            gripX: point.x - rect.x, gripY: point.y - rect.y, frame: rect.frame, pictured: rect.pictured
        } : {
            ref: null, type: what.type, x: point.x - what.w / 2, y: point.y - what.h / 2, w: what.w, h: what.h,
            gripX: what.w / 2, gripY: what.h / 2, frame: null, pictured: false
        };
    }

    function updateDrag(point: var): void {
        if (!root.held || root.settling)
            return;
        if (!root.moved) {
            const dx = point.x - root.pressPoint.x, dy = point.y - root.pressPoint.y;
            if (dx * dx + dy * dy <= 36)
                return;
            root.moved = true;
            root.selected = "";
        }
        root.pointer = Qt.point(point.x, point.y);
        const h = root.held;
        const next = root.actionFor(point, h.ref, h.type, h.ref ? { x: root.heldX, y: root.heldY, w: h.w, h: h.h } : null, root.dragTargets);
        if (JSON.stringify(next) === JSON.stringify(root.action))
            return;
        root.action = next;
        const plan = LayoutDrop.arrange(root.dragTargets, next, h.ref, root.sizeInRow(), Tokens.spacing.medium);
        root.slot = plan.slot;
        root.shiftFrames(plan.shifts, true);
    }

    // A kind from the panel has no size yet: about that of an icon
    function sizeInRow(): var {
        return root.held.ref ? { w: root.held.w, h: root.held.h } : { w: Tokens.sizes.bar.innerWidth, h: Tokens.sizes.bar.innerWidth };
    }

    function shiftFrames(shifts: var, sliding: bool): void {
        for (const target of root.dragTargets) {
            for (const item of target.items) {
                if (!item.frame) // Gone in the meantime
                    continue;
                const by = shifts.find(s => s.surfaceId === target.surfaceId && s.instance === item.instance);
                item.frame.sliding = sliding;
                item.frame.shiftX = by?.x ?? 0;
                item.frame.shiftY = by?.y ?? 0;
            }
        }
    }

    // Let go. A click selects; otherwise the picture glides to the free place, or back.
    // Returns whether something will change.
    function endDrag(): bool {
        if (!root.held || root.settling)
            return false;
        if (!root.moved) {
            const clicked = root.held.ref?.instance ?? "";
            root.cancelDrag();
            root.selected = clicked !== root.selected ? clicked : "";
            return false;
        }
        const h = root.held;
        const removes = root.action.kind === "remove";
        // One from the panel shows its name while it is held; it lands with its middle on the place
        root.landing = removes || (!root.slot && !h.ref) ? { x: root.heldX, y: root.heldY }
            : root.slot ? { x: root.slot.x + (root.slot.w - h.w) / 2, y: root.slot.y + (root.slot.h - h.h) / 2 }
            : { x: h.x, y: h.y };
        root.settling = true;
        settleTimer.restart();
        return root.action.kind !== "none";
    }

    // Everything goes to its real place in one step: the shifts go and the layout comes
    function finish(): void {
        if (!root.settling)
            return;
        const action = root.action;
        root.cancelDrag();
        root.applyAction(action);
    }

    function cancelDrag(): void {
        settleTimer.stop();
        if (root.held)
            root.shiftFrames([], false);
        root.settling = false;
        root.held = null;
        root.moved = false;
        root.action = { kind: "none" };
        root.slot = null;
        root.dragTargets = [];
    }

    // ── Without dragging ─────────────────────────────────────────────────────
    // The + of a kind in the panel: to the last part of the bar, on its inner side
    function add(type: string): void {
        const before = root.placedWidgets.map(w => w.instance);
        if (root.applyAction({ kind: "add", type: type, target: { surfaceId: "shell", region: "end", index: 0 } }))
            root.selected = root.placedWidgets.find(w => w.meta.id === type && !before.includes(w.instance))?.instance ?? "";
    }

    function removeSelected(): void {
        const ref = root.findInstance(root.selected);
        root.selected = "";
        if (ref)
            root.applyAction({ kind: "remove", ref: ref });
    }

    // Where one step earlier or later leads, or null at the end
    function stepOf(step: int): var {
        const ref = root.findInstance(root.selected);
        const surface = ref ? SurfaceLayout.layout.surfaces.find(s => s.id === ref.surfaceId) : null;
        if (!surface)
            return null;
        const regions = surface.kind === "frame" ? ["start", "center", "end"] : [""];
        const lists = regions.map(r => r ? surface.regions[r] : surface.items);
        const to = LayoutDrop.stepFrom(lists, ref.instance, step);
        return to ? { kind: "move", ref: ref, target: { surfaceId: surface.id, region: regions[to.list], index: to.index } } : null;
    }

    function moveSelected(step: int): void {
        const move = root.stepOf(step);
        if (move)
            root.applyAction(move);
    }

    // The next one in the order on the screen, for the Tab key and the first arrow
    function selectNext(step: int): void {
        const all = root.placedWidgets;
        if (!all.length)
            return;
        const at = all.findIndex(w => w.instance === root.selected);
        root.selected = all[at < 0 ? (step > 0 ? 0 : all.length - 1) : (at + step + all.length) % all.length].instance;
    }

    // Out of the bar, on purpose: into a window of its own or a panel at an edge
    function takeOut(edge: string): void {
        const ref = root.findInstance(root.selected);
        if (ref)
            root.applyAction(edge ? { kind: "create-panel", ref: ref, slot: edge } : { kind: "create-window", ref: ref });
    }

    function setOption(key: string, value: var): void {
        const ref = root.findInstance(root.selected);
        if (ref && !SurfaceLayout.commit(LayoutSchema.setWidgetOption(SurfaceLayout.layout, ref, key, value)))
            root.showMessage(SurfaceLayout.lastError);
        root.settleTargets();
    }

    function undo(): void {
        root.cancelDrag();
        SurfaceLayout.undo();
        root.settleTargets();
    }

    function redo(): void {
        root.cancelDrag();
        SurfaceLayout.redo();
        root.settleTargets();
    }

    function reset(): void {
        root.selected = "";
        if (!SurfaceLayout.reset())
            root.showMessage(SurfaceLayout.lastError);
        root.settleTargets();
    }

    function openSettings(): void {
        const place = root.selection?.meta?.settings;
        if (!place)
            return;
        root.settingsRequested(place); // First, or the page it was opened from returns
        root.leave();
    }

    function stateJson(): string {
        return JSON.stringify({
            active: root.active,
            screen: {
                name: root.screenName,
                width: root.screenWidth,
                height: root.screenHeight
            },
            targets: root.targets.length,
            panel: root.panelRect,
            dragging: root.dragging,
            selected: root.selected
        });
    }
}
