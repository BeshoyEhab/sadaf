pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.Config
import qs.components
import qs.services

// Shuts the computer down after a few seconds, seen on the red button of the session menu.
// It only counts while that menu is open: closing it in any way, choosing something else, locking
// the screen or a computer that slept meanwhile ends it. Closing the lid shuts down at once.
Singleton {
    id: root

    property DrawerVisibilities shownOn: null // The menu it counts in; null again when its screen goes
    property bool seen // The button is there
    property real endsAt
    property real lastLook
    property int left
    property bool lidWasClosed
    readonly property int total: Math.max(3, GlobalConfig.session.shutdownDelay)
    readonly property bool counting: shownOn !== null

    // Again while it counts: cancel
    function toggle(): string {
        if (counting) {
            cancel();
            return "cancelled";
        }
        const visibilities = Visibilities.getForActive();
        if (!visibilities || !GlobalConfig.session.enabled || DesktopView.locked)
            return "not possible";
        if (Hypr.hasFullscreen(Hypr.focusedMonitor?.activeWorkspace) && !GlobalConfig.general.showOverFullscreen) {
            Toaster.toast(qsTr("Shutdown not started"), qsTr("Leave fullscreen first, so that you can see the countdown"), "power_settings_new");
            return "fullscreen";
        }
        seen = false;
        left = total;
        shownOn = visibilities;
        visibilities.session = true;
        return "started";
    }

    // Called by the button when it is there, so nothing counts unseen
    function begin(): void {
        if (!counting || seen)
            return;
        lid.reload();
        lidWasClosed = lid.closed;
        lastLook = Date.now();
        endsAt = lastLook + total * 1000;
        seen = true;
    }

    function cancel(): void {
        const menu = shownOn;
        shownOn = null;
        seen = false;
        if (menu)
            menu.session = false;
    }

    function now(): void {
        if (!counting)
            return;
        cancel();
        Quickshell.execDetached(GlobalConfig.session.commands.shutdown);
    }

    function look(): void {
        const time = Date.now();
        const slept = time - lastLook > 3000 || time < lastLook;
        lastLook = time;
        if (slept)
            return cancel();
        lid.reload();
        if (lid.closed && !lidWasClosed || time >= endsAt)
            return now();
        lidWasClosed = lid.closed;
        left = Math.ceil((endsAt - time) / 1000);
    }

    Timer {
        interval: 200
        repeat: true
        running: root.counting && root.seen
        onTriggered: root.look()
    }

    // The menu never came, for example because it is off on this screen
    Timer {
        interval: 2000
        running: root.counting && !root.seen
        onTriggered: root.cancel()
    }

    Connections {
        function onSessionChanged(): void {
            if (!root.shownOn?.session)
                root.cancel();
        }

        target: root.shownOn
    }

    Connections {
        function onLockedChanged(): void {
            root.cancel();
        }

        target: DesktopView
    }

    FileView {
        id: lid

        readonly property bool closed: loaded && text().includes("closed")

        path: "/proc/acpi/button/lid/LID/state"
        blockLoading: true
        printErrors: false
    }

    IpcHandler {
        function toggle(): string {
            return root.toggle();
        }

        function cancel(): void {
            root.cancel();
        }

        function state(): string {
            return root.counting ? String(root.left) : "off";
        }

        target: "shutdown"
    }
}
