import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

// The focus timer with its buttons; in the bar popout and the utilities card.
ColumnLayout {
    id: root

    property bool showOptions

    onVisibleChanged: {
        if (!visible)
            showOptions = false;
    }

    spacing: Tokens.spacing.medium

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.medium

        StyledRect {
            implicitWidth: implicitHeight
            implicitHeight: icon.implicitHeight + Tokens.padding.large

            radius: Tokens.rounding.full
            color: FocusTimer.working ? Colours.palette.m3secondary : Colours.palette.m3secondaryContainer

            MaterialIcon {
                id: icon

                anchors.centerIn: parent
                text: FocusTimer.icon
                color: FocusTimer.working ? Colours.palette.m3onSecondary : Colours.palette.m3onSecondaryContainer
                fontStyle: Tokens.font.icon.large
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: FocusTimer.active ? FocusTimer.clock : FocusTimer.name
                font: Tokens.font.body.medium
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                text: {
                    const s = FocusTimer.settings;
                    if (!FocusTimer.active)
                        return qsTr("%1 min work, %2 min break").arg(s.work).arg(s.shortBreak);
                    if (FocusTimer.paused)
                        return qsTr("Paused");
                    // TRANSLATORS: "Focus, 1 of 4": which work period this is
                    return FocusTimer.phase === "work" ? qsTr("%1, %2 of %3").arg(FocusTimer.name).arg(FocusTimer.state.round).arg(s.rounds) : FocusTimer.name;
                }
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }

        IconButton {
            visible: FocusTimer.active
            type: IconButton.Text
            icon: "stop"
            tooltip: qsTr("Stop")
            onClicked: FocusTimer.stop()
        }

        IconButton {
            visible: FocusTimer.active
            type: IconButton.Text
            icon: "skip_next"
            tooltip: qsTr("Skip to the next period")
            onClicked: FocusTimer.skip()
        }

        IconButton {
            type: IconButton.Text
            icon: root.showOptions ? "expand_less" : "expand_more"
            tooltip: root.showOptions ? qsTr("Hide the options") : qsTr("Lengths and options")
            onClicked: root.showOptions = !root.showOptions
        }

        IconButton {
            icon: FocusTimer.active && !FocusTimer.paused ? "pause" : "play_arrow"
            tooltip: FocusTimer.active ? (FocusTimer.paused ? qsTr("Resume") : qsTr("Pause")) : qsTr("Start")
            onClicked: FocusTimer.active ? FocusTimer.togglePause() : FocusTimer.start()
        }
    }

    StyledProgressBar {
        visible: FocusTimer.active
        Layout.fillWidth: true
        implicitHeight: Tokens.padding.small
        value: FocusTimer.progress
    }

    Loader {
        Layout.fillWidth: true
        active: root.showOptions
        visible: active

        sourceComponent: FocusTimerOptions {}
    }
}
