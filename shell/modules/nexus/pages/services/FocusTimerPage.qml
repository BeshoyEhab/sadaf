import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Focus timer")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: qsTr("Lengths")
        }

        StepperRow {
            first: true
            label: qsTr("Work")
            subtext: qsTr("Minutes. New lengths count from the next period.")
            value: FocusTimer.settings.work
            from: 1
            to: 180
            stepSize: 5
            onMoved: v => FocusTimer.set("work", v)
        }

        StepperRow {
            label: qsTr("Short break")
            subtext: qsTr("Minutes")
            value: FocusTimer.settings.shortBreak
            from: 1
            to: 60
            onMoved: v => FocusTimer.set("shortBreak", v)
        }

        StepperRow {
            label: qsTr("Long break")
            subtext: qsTr("Minutes, after the last round")
            value: FocusTimer.settings.longBreak
            from: 1
            to: 120
            stepSize: 5
            onMoved: v => FocusTimer.set("longBreak", v)
        }

        StepperRow {
            last: true
            label: qsTr("Rounds")
            subtext: qsTr("Work periods before a long break")
            value: FocusTimer.settings.rounds
            from: 2
            to: 12
            onMoved: v => FocusTimer.set("rounds", v)
        }

        SectionHeader {
            text: qsTr("Behaviour")
        }

        ToggleRow {
            first: true
            text: qsTr("Silence notifications")
            subtext: qsTr("Do not disturb while working, not during breaks")
            checked: FocusTimer.settings.silence
            onToggled: FocusTimer.set("silence", checked)
        }

        ToggleRow {
            text: qsTr("Sound")
            subtext: qsTr("Play a sound when a period ends")
            checked: FocusTimer.settings.sound
            onToggled: FocusTimer.set("sound", checked)
        }

        ToggleRow {
            text: qsTr("Continue by itself")
            subtext: qsTr("Start the next period without pressing play")
            checked: FocusTimer.settings.auto
            onToggled: FocusTimer.set("auto", checked)
        }

        ToggleRow {
            last: true
            text: qsTr("Show in the utilities panel")
            subtext: qsTr("The card with the start button")
            checked: FocusTimer.settings.card
            onToggled: FocusTimer.set("card", checked)
        }
    }
}
