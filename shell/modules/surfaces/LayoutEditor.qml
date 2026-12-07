pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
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

    readonly property var paletteWidgets: Registry.registry().filter(w => !w.allowHelpers)

    // Single source of editor chrome geometry: the canvas renders these rects,
    // the canvas tells the drop resolver about them, and IPC reports them.
    readonly property var trashRect: ({
        x: screenWidth - 72,
        y: screenHeight - 72,
        w: 56,
        h: 56
    })
    readonly property var paletteRect: {
        const w = Math.min(screenWidth * 0.6, 720);
        return { x: (screenWidth - w) / 2, y: screenHeight - 112 - 16, w: w, h: 112 };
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

        const fullscreen = Hypr.focusedWorkspace?.toplevels?.values.some(t => (t.lastIpcObject?.fullscreen ?? 0) > 0) ?? false;
        if (fullscreen) {
            root.showMessage(qsTr("Exit fullscreen before arranging widgets"));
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
        root.screenWidth = monitor.width;
        root.screenHeight = monitor.height;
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
    function registerSurface(key: string, screenName: string, provider: var): void {
        const next = [];
        for (var i = 0; i < root.surfaceProviders.length; i++) {
            if (root.surfaceProviders[i].key !== key)
                next.push(root.surfaceProviders[i]);
        }
        next.push({ key: key, screenName: screenName, provider: provider });
        root.surfaceProviders = next;
        if (root.active)
            root.refreshTargets();
    }

    function unregisterSurface(key: string): void {
        const next = [];
        for (var i = 0; i < root.surfaceProviders.length; i++) {
            if (root.surfaceProviders[i].key !== key)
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
                            instance: token
                        };
                    }
                }
            }
        }
        return null;
    }

    // Resolve a pointer into the one action a drop performs. The trash is a
    // circle around the trash card and the palette is chrome the pointer can
    // cross without dropping onto the screen behind it.
    function actionFor(point, ref, type): var {
        const trash = root.trashRect;
        return LayoutDrop.resolveDrop(root.targets, point, {
            ref: ref,
            type: type,
            screen: { width: root.screenWidth, height: root.screenHeight },
            band: 48,
            trash: { x: trash.x + trash.w / 2, y: trash.y + trash.h / 2, r: trash.w / 2 },
            chrome: [root.paletteRect]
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
    function beginDrag(desc): void {
        const d = desc || {};
        const ref = d.instance ? root.findInstance(d.instance) : null;
        const pointer = d.pointer || { x: 0, y: 0 };
        root.drag = {
            active: true,
            source: d.source || (ref ? "target" : "palette"),
            type: d.type || "",
            instance: d.instance || "",
            ref: ref,
            pointer: pointer
        };
        root.dragAction = root.actionFor(pointer, ref, root.drag.type);
    }

    function updateDrag(point): void {
        if (!root.drag.active)
            return;
        const pointer = { x: point?.x ?? 0, y: point?.y ?? 0 };
        root.drag = Object.assign({}, root.drag, { pointer: pointer });
        root.dragAction = root.actionFor(pointer, root.drag.ref, root.drag.type);
    }

    // Commit the last resolved action. Returns false for a cancelled drag or a
    // refusal (the refusal is already on screen via applyAction).
    function endDrag(): bool {
        if (!root.drag.active)
            return false;
        const action = root.dragAction;
        root.cancelDrag();
        if (!action || action.kind === "none")
            return false;
        return root.applyAction(action);
    }

    function cancelDrag(): void {
        root.drag = { active: false, source: "", type: "", instance: "", ref: null, pointer: { x: 0, y: 0 } };
        root.dragAction = null;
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
