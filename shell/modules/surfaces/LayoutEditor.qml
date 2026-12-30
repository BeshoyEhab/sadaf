pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.Config
import qs.services
import "../widgets/WidgetRegistry.js" as Registry
import "LayoutDrop.js" as LayoutDrop
import "LayoutSchema.js" as LayoutSchema

// The layout editor's session state: which screen is being edited, the live
// rects every hosting surface registered, and the palette/trash geometry the
// canvas draws. Pure state + a provider registry; the canvas owns the
// rendering and SurfaceLayout owns history/validation.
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

    // What can still be added: most widgets exist once, wherever they are
    readonly property var paletteWidgets: {
        const placed = LayoutSchema.placedTypes(SurfaceLayout.layout);
        return Registry.registry().filter(w => !w.allowHelpers && !(w.singleton && placed.includes(w.id)));
    }

    // Single source of editor chrome geometry: the canvas renders these rects,
    // the canvas tells the drop resolver about them, and IPC reports them.
    // The palette and the bin stand clear of a bar at the bottom or on the right
    readonly property var dockRect: dockRectFor(targets)
    readonly property real clearRight: dockRect && dockRect.h > dockRect.w && dockRect.x > screenWidth / 2 ? screenWidth - dockRect.x : 0
    readonly property real clearBottom: dockRect && dockRect.w > dockRect.h && dockRect.y > screenHeight / 2 ? screenHeight - dockRect.y + 28 : 0 // And of the names of its parts

    readonly property var trashRect: ({
        x: screenWidth - clearRight - 72,
        y: screenHeight - clearBottom - 72,
        w: 56,
        h: 56
    })

    // The palette is a grid, not a scrolling strip: the chips are all visible,
    // so a widget can never be stranded outside the card. The chip size and the
    // grid metrics live here so the card (drop chrome), the canvas and the row
    // count cannot disagree.
    readonly property int paletteChipWidth: 104
    readonly property int paletteChipHeight: 52
    readonly property int paletteColumns: Math.max(1, Math.floor(
        (Math.min(screenWidth * 0.6, 720) - Tokens.padding.medium * 2 + Tokens.spacing.small)
        / (paletteChipWidth + Tokens.spacing.small)))
    readonly property int paletteRows: Math.max(1, Math.ceil(paletteWidgets.length / paletteColumns))
    readonly property var paletteRect: {
        const w = Math.min(screenWidth * 0.6, 720);
        const h = paletteRows * paletteChipHeight + (paletteRows - 1) * Tokens.spacing.small
            + Tokens.padding.medium * 2;
        return { x: (screenWidth - w) / 2, y: screenHeight - clearBottom - h - 16, w: w, h: h };
    }

    property var surfaceProviders: []
    property var windowProviders: []

    // Window geometry is the one thing a widget host cannot know: the
    // compositor places the toplevel. Keyed by surface id, in screen
    // coordinates (hyprctl's global `at` minus the monitor origin).
    property var windowGeometry: ({})

    // Live pointer drag, owned here so the canvas is pure rendering: the canvas
    // calls beginDrag/updateDrag/endDrag, the editor resolves and commits.
    // `ref` is set for a widget drag, `type` for a palette chip.
    property var drag: ({ active: false, source: "", type: "", instance: "", ref: null, pointer: { x: 0, y: 0 } })
    property var dragAction: null

    // The layout as it was when the drag started. Every preview is computed
    // from this baseline, so reflowing does not compound, and a drop restores
    // it before the single real commit. `dragTargets` is frozen for the same
    // reason: resolving against live, reflowing rects would oscillate.
    property string dragBaseline: ""
    property var dragTargets: []

    // A press on a widget is not a drag until the pointer actually moves;
    // otherwise a plain click would resolve to the neighbouring slot and
    // silently reorder the widget.
    property var pressPoint: ({ x: 0, y: 0 })
    property bool dragMoved: false

    // The dragged widget's live rect, after the preview has reflowed it into the
    // slot it would occupy. This is the "ghost": the real widget is already
    // where it will land, so the canvas only needs to ring it.
    readonly property var dragSlot: {
        if (!root.drag.active || !root.drag.ref)
            return null;
        return root.rectOf(root.drag.ref.instance);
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
                        region: target.region || ""
                    };
                }
            }
        }
        return null;
    }

    Timer {
        interval: 250
        repeat: true
        running: root.active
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
        root.selected = "";
        root.active = false;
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
        if (!root.active || clientsProc.running)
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
                rawIndex: item.rawIndex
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
    function rawIndexOf(host, instance, fallback): int {
        const list = host.items || [];
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].instance === instance)
                return i;
        }
        return fallback;
    }

    // One frame-region target. Returns null on another screen so a provider
    // registered by a non-focused monitor contributes nothing.
    function regionTarget(screenName: string, region: string, host): var {
        if (!host || screenName !== root.screenName)
            return null;
        const origin = host.mapToItem(null, 0, 0);
        const items = [];
        const frames = host.frames || [];
        for (var i = 0; i < frames.length; i++) {
            const frame = frames[i];
            if (!frame)
                continue;
            const instance = frame.item?.instance ?? "";
            const p = frame.mapToItem(null, 0, 0);
            items.push({
                instance: instance,
                type: frame.entryId ?? "",
                x: p.x,
                y: p.y,
                w: frame.width,
                h: frame.height,
                rawIndex: frame.rawIndex ?? root.rawIndexOf(host, instance, i),
                enabled: true
            });
        }
        return {
            surfaceId: "shell",
            region: region,
            kind: "frame",
            orientation: host.orientation || "vertical",
            x: origin.x,
            y: origin.y,
            w: host.width,
            h: host.height,
            rawCount: (host.items || []).length,
            items: items
        };
    }

    function refreshTargets(): void {
        if (!root.active) {
            if (root.targets.length > 0)
                root.targets = [];
            return;
        }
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
        root.targets = out;
    }

    function targetsJson(): string {
        return JSON.stringify(root.targets);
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

    // Union of the frame targets, stretched along the bar's axis to the screen
    // edges. A point anywhere in that column/row belongs to the bar even
    // between regions or just past its first/last widget, so it must not fall
    // through to the screen-edge panel band (which is what turned a small
    // overshoot into a new top/bottom panel).
    function dockRectFor(list): var {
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
            return { x: left, y: 0, w: right - left, h: root.screenHeight };
        return { x: 0, y: top, w: root.screenWidth, h: bottom - top };
    }

    // Resolve a pointer into the one action a drop performs. The trash is a
    // circle around the trash card and the palette is chrome the pointer can
    // cross without dropping onto the screen behind it. `targets` defaults to
    // the live rects; a drag passes its frozen snapshot so reflowing widgets
    // cannot move the thresholds under the pointer.
    function actionFor(point, ref, type, targets): var {
        const trash = root.trashRect;
        const list = targets || root.targets;
        return LayoutDrop.resolveDrop(list, point, {
            ref: ref,
            type: type,
            screen: { width: root.screenWidth, height: root.screenHeight },
            band: 48,
            dock: root.dockRectFor(list),
            trash: { x: trash.x + trash.w / 2, y: trash.y + trash.h / 2, r: trash.w / 2 },
            chrome: [root.paletteRect]
        });
    }

    // The layout a drag is proposing, from the baseline captured at beginDrag.
    // Chrome, the screen edge, empty desktop and a window/panel destination all
    // preview the baseline: only the dock renders `itemsFor`, so previewing a
    // drop onto a window would make the widget vanish with no landing spot.
    function previewFor(action): string {
        const base = { version: 1, surfaces: JSON.parse(root.dragBaseline || "[]") };
        const frameDrop = action && action.target && action.target.surfaceId === "shell";
        var next = null;
        if (action && action.kind === "move" && action.ref && frameDrop)
            next = LayoutSchema.moveWidget(base, action.ref, action.target);
        else if (action && action.kind === "add" && action.type && frameDrop)
            next = LayoutSchema.addWidget(base, action.type, action.target);
        else if (action && action.kind === "remove" && action.ref)
            next = LayoutSchema.removeWidget(base, action.ref);
        return JSON.stringify((next || base).surfaces);
    }

    // Publish the preview and refresh the rects after the hosts relayout, so the
    // canvas rings the widget where it just moved. The assignment is skipped
    // when unchanged, so a pointer move inside one slot costs no relayout.
    function updatePreview(): void {
        if (!root.dragBaseline) {
            SurfaceLayout.preview = "";
            return;
        }
        const preview = root.previewFor(root.dragAction);
        if (SurfaceLayout.preview !== preview)
            SurfaceLayout.preview = preview;
        Qt.callLater(root.refreshTargets);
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
        root.refreshTargets();
        return true;
    }

    // `no-target` is distinct from `refused`: with the editor closed a drop is
    // not an error, it just has nowhere to land.
    function dropToken(token: string, point): string {
        if (!root.active)
            return "no-target";
        const ref = root.findInstance(token);
        const action = root.actionFor(point || { x: 0, y: 0 }, ref, ref ? "" : token);
        if (!action || action.kind === "none")
            return "refused";
        if (!root.applyAction(action))
            return "refused";
        return action.kind === "remove" ? "removed" : "ok";
    }

    // ── Drag session ─────────────────────────────────────────────────────────
    // `desc` is `{source, type?, instance?, pointer}`: a palette chip carries a
    // type, a placed widget an instance. `source` is inferred when omitted.
    // The drag freezes the layout and the target rects: every preview is
    // recomputed from the baseline (so reflow cannot compound) and every action
    // is resolved against the rects the user saw when the drag began (so the
    // reflow cannot move the thresholds under the pointer).
    function beginDrag(desc): void {
        const d = desc || {};
        const ref = d.instance ? root.findInstance(d.instance) : null;
        const pointer = d.pointer || { x: 0, y: 0 };
        root.dragBaseline = JSON.stringify(SurfaceLayout.layout.surfaces);
        root.dragTargets = (root.targets || []).slice();
        root.pressPoint = pointer;
        root.dragMoved = false;
        root.drag = {
            active: true,
            source: d.source || (ref ? "target" : "palette"),
            type: d.type || "",
            instance: d.instance || "",
            ref: ref,
            pointer: pointer
        };
        root.dragAction = root.actionFor(pointer, ref, root.drag.type, root.dragTargets);
        root.updatePreview();
    }

    function updateDrag(point): void {
        if (!root.drag.active)
            return;
        const pointer = { x: point?.x ?? 0, y: point?.y ?? 0 };
        if (!root.dragMoved) {
            const dx = pointer.x - root.pressPoint.x;
            const dy = pointer.y - root.pressPoint.y;
            root.dragMoved = dx * dx + dy * dy > 16;
        }
        root.drag = Object.assign({}, root.drag, { pointer: pointer });
        root.dragAction = root.actionFor(pointer, root.drag.ref, root.drag.type, root.dragTargets);
        root.updatePreview();
    }

    // Commit the last resolved action. Returns false for a click (no movement),
    // a cancelled drag or a refusal (the refusal is already on screen via
    // applyAction). The preview is dropped first: commit must read the
    // committed layout, and the bar must be back on it before the single write.
    function endDrag(): bool {
        if (!root.drag.active)
            return false;
        const action = root.dragAction;
        const moved = root.dragMoved;
        const clicked = moved ? "" : root.drag.instance;
        root.cancelDrag();
        root.selected = clicked !== root.selected ? clicked : "";
        if (!moved || !action || action.kind === "none")
            return false;
        return root.applyAction(action);
    }

    function removeSelected(): void {
        if (root.selection)
            root.applyAction({ kind: "remove", ref: root.selection.ref });
        root.selected = "";
    }

    function setOption(key: string, value: var): void {
        if (root.selection && !SurfaceLayout.commit(LayoutSchema.setWidgetOption(SurfaceLayout.layout, root.selection.ref, key, value)))
            root.showMessage(SurfaceLayout.lastError);
        Qt.callLater(root.refreshTargets);
    }

    function openSettings(): void {
        const place = root.selection?.meta?.settings;
        if (!place)
            return;
        root.settingsRequested(place); // First, or the page it was opened from returns
        root.leave();
    }

    function cancelDrag(): void {
        SurfaceLayout.preview = "";
        root.drag = { active: false, source: "", type: "", instance: "", ref: null, pointer: { x: 0, y: 0 } };
        root.dragAction = null;
        root.dragBaseline = "";
        root.dragTargets = [];
        root.dragMoved = false;
        if (root.active)
            Qt.callLater(root.refreshTargets);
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
            palette: root.paletteRect,
            trash: root.trashRect
        });
    }
}
