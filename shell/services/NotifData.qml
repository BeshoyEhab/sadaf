pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Caelestia
import Caelestia.Config
import qs.services
import qs.utils
import "NotifRules.js" as NotifRules

QtObject {
    id: notif

    property bool popup
    property bool closed
    property bool used // Its action was run: whatever the app does next, it stays in the history
    property var locks: new Set()

    property date time: new Date()
    readonly property string timeStr: {
        const m = Math.floor((Notifs.now - time.getTime()) / 60000);
        if (m < 1)
            return qsTr("now");
        const h = Math.floor(m / 60);
        const d = Math.floor(h / 24);
        return d > 0 ? `${d}d` : h > 0 ? `${h}h` : `${m}m`;
    }

    property Notification notification
    property string id
    property string summary
    property string body
    property string appIcon
    property string appName
    property string image
    property var hints // Hints are not persisted across restarts
    property real expireTimeout: GlobalConfig.notifs.defaultExpireTimeout
    property int urgency: NotificationUrgency.Normal
    property bool resident
    property bool hasActionIcons
    property list<var> actions

    // Only matters while the popup counts down
    readonly property bool hasFullscreen: {
        if (!popup)
            return false;
        const monitor = Hypr.focusedMonitor;
        const specialName = Hypr.specialNameFor(monitor);
        if (specialName) {
            const specialWs = Hypr.workspaces.values.find(ws => ws.name === specialName);
            return specialWs?.toplevels.values.some(t => t.lastIpcObject.fullscreen > 1) ?? false;
        }
        return monitor?.activeWorkspace?.toplevels.values.some(t => t.lastIpcObject.fullscreen > 1) ?? false;
    }

    // What this notification is about, and what follows from it (NotifRules.js)
    readonly property var rule: NotifRules.classify({
        appName: appName,
        summary: summary,
        body: body,
        hints: hints,
        critical: urgency === NotificationUrgency.Critical
    })
    readonly property var buttons: NotifRules.buttons(rule, actions)
    readonly property string icon: rule.icon || Icons.getNotifIcon(summary, urgency)
    readonly property string bodyMarkup: NotifRules.render(body)
    readonly property string bodyText: NotifRules.plain(body)

    // Always expire if the active workspace has a fullscreen window
    readonly property bool expires: !rule.sticky && (GlobalConfig.notifs.expire || hasFullscreen)
    readonly property int showTime: {
        const time = expireTimeout > 0 ? expireTimeout : hasFullscreen ? GlobalConfig.notifs.fullscreenExpireTimeout : GlobalConfig.notifs.defaultExpireTimeout;
        return Math.max(time, rule.minTime);
    }
    property real timeLeft // ms, as of the last pause or start
    property real startedAt
    readonly property bool counting: timer.running
    property bool held // The pointer is on the popup

    readonly property Timer timer: Timer {
        onTriggered: {
            if (notif.expires)
                notif.popup = false;
        }
    }

    onPopupChanged: {
        if (popup)
            restart();
        else if (rule.transient)
            close();
    }
    onExpiresChanged: restart()

    readonly property LazyLoader dummyImageLoader: LazyLoader {
        active: false

        // qmllint disable uncreatable-type
        PanelWindow {
            // qmllint enable uncreatable-type
            implicitWidth: TokenConfig.sizes.notifs.image
            implicitHeight: TokenConfig.sizes.notifs.image
            color: "transparent"
            mask: Region {}

            Image {
                function tryCache(): void {
                    if (status !== Image.Ready || width != TokenConfig.sizes.notifs.image || height != TokenConfig.sizes.notifs.image)
                        return;

                    const cacheKey = notif.appName + notif.summary + notif.id + notif.image;
                    let h1 = 0xdeadbeef, h2 = 0x41c6ce57, ch;
                    for (let i = 0; i < cacheKey.length; i++) {
                        ch = cacheKey.charCodeAt(i);
                        h1 = Math.imul(h1 ^ ch, 2654435761);
                        h2 = Math.imul(h2 ^ ch, 1597334677);
                    }
                    h1 = Math.imul(h1 ^ (h1 >>> 16), 2246822507);
                    h1 ^= Math.imul(h2 ^ (h2 >>> 13), 3266489909);
                    h2 = Math.imul(h2 ^ (h2 >>> 16), 2246822507);
                    h2 ^= Math.imul(h1 ^ (h1 >>> 13), 3266489909);
                    const hash = (h2 >>> 0).toString(16).padStart(8, 0) + (h1 >>> 0).toString(16).padStart(8, 0);

                    const cache = `${Paths.notifimagecache}/${hash}.png`;
                    CUtils.saveItem(this, Qt.resolvedUrl(cache), () => {
                        notif.image = cache;
                        notif.dummyImageLoader.active = false;
                    });
                }

                anchors.fill: parent
                source: Qt.resolvedUrl(notif.image)
                fillMode: Image.PreserveAspectCrop
                cache: false
                asynchronous: true
                opacity: 0

                onStatusChanged: tryCache()
                onWidthChanged: tryCache()
                onHeightChanged: tryCache()
            }
        }
    }

    readonly property Connections conn: Connections {
        function onClosed(reason: int): void {
            // An app takes back what is no longer true, such as a call that ended.
            // After a click the server or the app closes it too; that is not a deletion.
            if (notif.closed || !notif.used)
                notif.close();
            else
                notif.retire();
        }

        function onSummaryChanged(): void {
            notif.summary = notif.notification.summary;
            notif.restart();
        }

        function onBodyChanged(): void {
            notif.body = notif.notification.body;
            notif.restart();
        }

        function onAppIconChanged(): void {
            notif.appIcon = notif.notification.appIcon;
        }

        function onAppNameChanged(): void {
            notif.appName = notif.notification.appName;
        }

        function onImageChanged(): void {
            notif.image = notif.notification.image;
            notif.maybeTriggerDummyImageLoader();
        }

        function onExpireTimeoutChanged(): void {
            notif.expireTimeout = notif.notification.expireTimeout;
            notif.restart();
        }

        function onUrgencyChanged(): void {
            notif.urgency = notif.notification.urgency;
        }

        function onResidentChanged(): void {
            notif.resident = notif.notification.resident;
        }

        function onHasActionIconsChanged(): void {
            notif.hasActionIcons = notif.notification.hasActionIcons;
        }

        function onActionsChanged(): void {
            // qmllint disable unresolved-type
            notif.actions = notif.notification.actions.map(a => ({
                        // qmllint enable unresolved-type
                        identifier: a.identifier,
                        text: a.text,
                        invoke: () => a.invoke()
                    }));
        }

        function onHintsChanged(): void {
            notif.hints = notif.notification.hints;
            notif.restart();
        }

        target: notif.notification
    }

    function restart(): void {
        timer.stop();
        timeLeft = showTime;
        if (!held)
            resume();
    }

    function pause(): void {
        held = true;
        if (!timer.running)
            return;
        timeLeft = Math.max(0, timeLeft - (Date.now() - startedAt));
        timer.stop();
    }

    function resume(): void {
        held = false;
        if (!popup || !expires || timer.running)
            return;
        // Not gone the moment the pointer leaves
        timeLeft = Math.min(showTime, Math.max(timeLeft, 1500));
        startedAt = Date.now();
        timer.interval = timeLeft;
        timer.start();
    }

    function maybeTriggerDummyImageLoader(): void {
        if (image && !image.startsWith("image://icon/") && !image.startsWith(Paths.notifimagecache))
            dummyImageLoader.active = true;
    }

    function lock(item: Item): void {
        locks.add(item);
    }

    function unlock(item: Item): void {
        locks.delete(item);
        if (closed)
            close();
    }

    // The app is done with it: from now on like one saved earlier
    function retire(): void {
        actions = [];
        notification = null;
        popup = false;
    }

    function close(): void {
        closed = true;
        if (locks.size === 0 && Notifs.list.includes(this)) {
            Notifs.list = Notifs.list.filter(n => n !== this);
            notification?.dismiss();
            // Deferred: the delegate calls this from its own destruction, and
            // its bindings still read this object until that has finished.
            Qt.callLater(() => notif.destroy());
        }
    }

    Component.onCompleted: {
        if (!notification)
            return;

        id = notification.id;
        summary = notification.summary;
        body = notification.body;
        appIcon = notification.appIcon;
        appName = notification.appName;
        image = notification.image;
        maybeTriggerDummyImageLoader();
        expireTimeout = notification.expireTimeout;
        hints = notification.hints;
        urgency = notification.urgency;
        resident = notification.resident;
        hasActionIcons = notification.hasActionIcons;
        // qmllint disable unresolved-type
        actions = notification.actions.map(a => ({
                    // qmllint enable unresolved-type
                    identifier: a.identifier,
                    text: a.text,
                    invoke: () => a.invoke()
                }));
        restart();
    }
}
