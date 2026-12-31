import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Power & lock")

    // The idle timeouts are stored in GeneralIdle.timeouts as a list of
    // { timeout (seconds), idleAction, enabled? } maps. Here we edit the entries
    // by index: 0 = lock, 1 = screen off (DPMS), 2 = suspend — preserving the
    // actions and treating a 0 value as "never" (enabled = false).
    function timeoutMinutes(index: int): int {
        const entry = GlobalConfig.general.idle.timeouts[index];
        if (!entry || entry.enabled === false)
            return 0;
        return Math.round((entry.timeout ?? 0) / 60);
    }

    function setTimeoutMinutes(index: int, minutes: int): void {
        const timeouts = [...GlobalConfig.general.idle.timeouts];
        const entry = timeouts[index];
        if (!entry)
            return;
        timeouts[index] = Object.assign({}, entry, minutes <= 0
            ? { enabled: false, timeout: 0 }
            : { enabled: true, timeout: Math.round(minutes * 60) });
        GlobalConfig.general.idle.timeouts = timeouts;
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: qsTr("When you are away")
        }

        StepperRow {
            first: true
            label: qsTr("Dim screen after")
            subtext: qsTr("Minutes without activity. 0 means never.")
            value: GlobalConfig.general.idle.dimAfter / 60
            from: 0
            to: 10
            stepSize: 0.5
            onMoved: v => GlobalConfig.general.idle.dimAfter = Math.round(v * 60)
        }

        StepperRow {
            label: qsTr("Lock screen after")
            subtext: qsTr("Minutes without activity. 0 means never.")
            value: root.timeoutMinutes(0)
            from: 0
            to: 120
            stepSize: 1
            onMoved: v => root.setTimeoutMinutes(0, Math.round(v))
        }

        StepperRow {
            label: qsTr("Turn screen off after")
            subtext: qsTr("Minutes without activity. 0 means never.")
            value: root.timeoutMinutes(1)
            from: 0
            to: 120
            stepSize: 1
            onMoved: v => root.setTimeoutMinutes(1, Math.round(v))
        }

        StepperRow {
            last: true
            label: qsTr("Sleep after")
            subtext: qsTr("Minutes without activity. 0 means never.")
            value: root.timeoutMinutes(2)
            from: 0
            to: 240
            stepSize: 1
            onMoved: v => root.setTimeoutMinutes(2, Math.round(v))
        }

        SectionHeader {
            text: qsTr("Lock and sleep")
        }

        ToggleRow {
            first: true
            text: qsTr("Lock before sleep")
            subtext: qsTr("Ask for the password when the computer wakes up")
            checked: GlobalConfig.general.idle.lockBeforeSleep
            onToggled: GlobalConfig.general.idle.lockBeforeSleep = checked
        }

        ToggleRow {
            last: true
            text: qsTr("Stay awake while something plays")
            subtext: qsTr("No dimming, locking or sleep during music and videos")
            checked: GlobalConfig.general.idle.inhibitWhenAudio
            onToggled: GlobalConfig.general.idle.inhibitWhenAudio = checked
        }

        SectionHeader {
            text: qsTr("Shut down after a countdown")
        }

        StepperRow {
            first: true
            last: true
            label: qsTr("Countdown")
            subtext: qsTr("Seconds. The button in the session menu turns red and counts. Press it to shut down now, Escape to cancel.")
            value: GlobalConfig.session.shutdownDelay
            from: 3
            to: 300
            stepSize: 1
            onMoved: v => GlobalConfig.session.shutdownDelay = v
        }

        SectionHeader {
            text: qsTr("Power")
        }

        NavRow {
            first: true
            icon: "battery_std"
            label: qsTr("Battery")
            status: qsTr("Charge limit, warnings and hibernate")
            onClicked: root.nState.openSubPage(1)
        }

        ToggleRow {
            text: qsTr("Eco mode")
            subtext: qsTr("Fewer effects, no video wallpaper, slower refresh")
            checked: PowerSaver.ecoActive
            onToggled: checked ? PowerSaver.enable() : PowerSaver.disable()
        }

        ToggleRow {
            text: qsTr("Eco mode on low battery")
            subtext: qsTr("Turns on at the low battery warning")
            checked: PowerSaver.autoOnBattery
            onToggled: PowerSaver.autoOnBattery = checked
        }

        ToggleRow {
            last: true
            text: qsTr("Tell me when eco mode changes")
            subtext: qsTr("Show a short message")
            checked: PowerSaver.toastOnChange
            onToggled: PowerSaver.toastOnChange = checked
        }

    }
}
