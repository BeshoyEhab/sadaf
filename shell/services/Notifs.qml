pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Caelestia
import Caelestia.Config
import qs.components.misc
import qs.services
import qs.utils
import "NotifHistory.js" as NotifHistory
import "NotifRules.js" as NotifRules

Singleton {
    id: root

    property list<NotifData> list: []
    readonly property list<NotifData> notClosed: list.filter(n => !n.closed)
    readonly property list<NotifData> popups: list.filter(n => n.popup)
    property alias dnd: props.dnd
    property bool quietChange

    // Saved notifications that are not on screen: plain records, newest first.
    // load() turns some into objects, and they turn back once nobody looks.
    property var older: []
    property bool loaded
    property string saved
    readonly property int count: notClosed.length + older.length

    // Sidebars and lock screens that show the list right now
    property int viewers

    // For "5m" and the like; one clock instead of one per notification
    property real now: Date.now()

    // The newest `count` saved ones, of one app if given
    function load(count: int, app: var): void {
        const found = NotifHistory.take(older, count, app);
        if (found.taken.length === 0)
            return;
        older = found.rest;
        const added = found.taken.map(r => notifComp.createObject(root, Object.assign({}, r, {
                time: new Date(r.time)
            })));
        list = NotifHistory.merge(list, added);
    }

    function unload(): void {
        // Those of this session stay: their buttons still work
        const idle = list.filter(n => !n.notification && !n.popup && !n.closed && n.locks.size === 0);
        if (idle.length === 0)
            return;
        older = NotifHistory.merge(older, idle.map(NotifHistory.toRecord));
        list = list.filter(n => !idle.includes(n));
        idle.forEach(n => n.destroy());
    }

    function clearApp(app: string): void {
        older = older.filter(r => (r.appName ?? "") !== app);
        for (const n of notClosed.filter(n => n.appName === app))
            n.close();
    }

    function clearAll(): void {
        older = [];
        for (const n of list.slice())
            n.close();
    }

    // Without the message, for whoever shows one of its own
    function setDndQuietly(on: bool): void {
        quietChange = true;
        dnd = on;
        quietChange = false;
    }

    function hasFullscreen(): bool {
        for (const monitor of Hypr.monitors.values) {
            if (monitor?.activeWorkspace?.toplevels.values.some(t => t.lastIpcObject.fullscreen > 1))
                return true;
        }
        return false;
    }

    function shouldShowPopup(): bool {
        if (props.dnd || PresentationMode.enabled || [...Visibilities.screens.values()].some(v => v.sidebar))
            return false;
        if (GlobalConfig.notifs.fullscreen === "off" && hasFullscreen())
            return false;
        return true;
    }

    // The newest popup stands for the older ones with the same title; they stay in the sidebar.
    // Of a player's songs only the current one is kept.
    function replaceOlder(notif: NotifData): void {
        for (const n of list.slice()) {
            if (n === notif || n.closed || n.appName !== notif.appName)
                continue;
            if (notif.rule.kind === "music" && n.rule.kind === "music")
                n.close();
            else if (n.popup && n.summary === notif.summary && (!n.rule.sticky || notif.rule.sticky))
                n.popup = false;
        }
    }

    // Any app or website can send a link: only web and mail addresses are opened
    function openLink(url: string): bool {
        const kind = NotifRules.linkKind(url);
        if (kind === "web")
            Quickshell.execDetached(["app2unit", "-O", "--", url]);
        else if (kind === "mail")
            Qt.openUrlExternally(url);
        return kind !== "";
    }

    // What a click on the notification does. False when the app offers nothing.
    function activate(notif: NotifData): bool {
        const usable = notif.actions.filter(a => typeof a.invoke === "function");
        const action = usable.find(a => a.identifier === "default") ?? (GlobalConfig.notifs.actionOnClick && usable.length === 1 ? usable[0] : null);
        if (!action)
            return false;
        notif.used = true;
        action.invoke();
        return true;
    }

    // A button from NotifRules.buttons(). False when the notification should stay on screen.
    function press(notif: NotifData, button: var): bool {
        switch (button.kind) {
        case "action":
            notif.used = true;
            notif.actions.find(a => a.identifier === button.value)?.invoke();
            return true;
        case "code":
            Quickshell.clipboardText = button.value;
            return false;
        case "folder":
            Quickshell.execDetached(["app2unit", "--", ...GlobalConfig.general.apps.explorer, button.value.slice(0, button.value.lastIndexOf("/"))]);
            return true;
        default:
            return openLink(button.value);
        }
    }

    onDndChanged: {
        if (quietChange || !GlobalConfig.utilities.toasts.dndChanged)
            return;

        if (dnd)
            Toaster.toast(qsTr("Do not disturb enabled"), qsTr("Popup notifications are now disabled"), "do_not_disturb_on");
        else
            Toaster.toast(qsTr("Do not disturb disabled"), qsTr("Popup notifications are now enabled"), "do_not_disturb_off");
    }

    onListChanged: {
        if (loaded)
            saveTimer.restart();
    }

    onOlderChanged: {
        if (loaded)
            saveTimer.restart();
    }

    Timer {
        running: root.viewers > 0 || root.popups.length > 0
        repeat: true
        triggeredOnStart: true
        interval: 15000
        onTriggered: root.now = Date.now()
    }

    Timer {
        running: root.loaded && root.viewers === 0
        interval: 5000
        onTriggered: root.unload()
    }

    // Long after the start, so that it is in nobody's way
    Timer {
        running: root.loaded
        interval: 120000
        onTriggered: Quickshell.execDetached(["nice", "-n", "19", `${Quickshell.shellDir}/scripts/prune_notif_images.sh`, Paths.notifimagecache, storage.path])
    }

    Timer {
        id: saveTimer

        interval: 4000
        onTriggered: {
            const text = NotifHistory.stringify(root.notClosed.filter(n => !n.rule.transient), root.older);
            // Loading and unloading change nothing worth writing
            if (text === root.saved)
                return;
            root.saved = text;
            storage.setText(text);
        }
    }

    PersistentProperties {
        id: props

        property bool dnd

        reloadableId: "notifs"
    }

    NotificationServer {
        id: server

        keepOnReload: false
        actionsSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        bodyMarkupSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: notif => {
            notif.tracked = true;

            const comp = notifComp.createObject(root, {
                popup: root.shouldShowPopup(),
                notification: notif
            });
            root.list = [comp, ...root.list];
            root.replaceOlder(comp);
        }
    }

    FileView {
        id: storage

        printErrors: false
        path: `${Paths.state}/notifs.json`
        onLoaded: {
            root.saved = text();
            root.older = NotifHistory.parse(root.saved);
            root.loaded = true;
        }
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound) {
                root.loaded = true;
                Qt.callLater(() => setText("[]"));
            }
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "clearNotifs"
        description: "Clear all notifications"
        onPressed: root.clearAll()
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "toggleDnd"
        description: "Toggle do not disturb"
        onPressed: root.dnd = !root.dnd
    }

    IpcHandler {
        function clear(): void {
            root.clearAll();
        }

        function isDndEnabled(): bool {
            return props.dnd;
        }

        function toggleDnd(): void {
            props.dnd = !props.dnd;
        }

        function enableDnd(): void {
            props.dnd = true;
        }

        function disableDnd(): void {
            props.dnd = false;
        }

        target: "notifs"
    }

    Component {
        id: notifComp

        NotifData {}
    }
}
