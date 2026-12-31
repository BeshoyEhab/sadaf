pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Grid {
    id: root

    // The screen edge it opens from; the border there is part of the padding
    readonly property string edge: PanelPlaces.edge("session")
    readonly property real edgePad: CUtils.clamp(padding - Config.border.thickness, 0, padding)

    required property DrawerVisibilities visibilities
    property Item armed // The button waiting for a second press
    readonly property bool counting: ShutdownTimer.shownOn === visibilities

    property bool ready

    function showCountdown(): void {
        if (!counting || !ready)
            return;
        shutdown.forceActiveFocus();
        ShutdownTimer.begin();
    }

    onCountingChanged: showCountdown()
    Component.onCompleted: {
        ready = true;
        showCountdown();
    }

    Timer {
        id: disarm

        interval: 4000
        onTriggered: root.armed = null
    }

    padding: Tokens.padding.large
    leftPadding: edge === "left" ? edgePad : padding
    rightPadding: edge === "right" ? edgePad : padding
    topPadding: edge === "top" ? edgePad : padding
    bottomPadding: edge === "bottom" ? edgePad : padding
    columns: PanelPlaces.isSide("session") ? 1 : 5
    spacing: Tokens.spacing.large

    SessionButton {
        id: logout

        icon: Config.session.icons.logout
        command: Config.session.commands.logout
        label: qsTr("Log out")

        KeyNavigation.down: shutdown
        KeyNavigation.right: shutdown

        Component.onCompleted: {
            if (!root.counting)
                forceActiveFocus();
        }

        Connections {
            function onLauncherChanged(): void {
                if (!root.visibilities.launcher && !root.counting)
                    logout.forceActiveFocus();
            }

            target: root.visibilities
        }
    }

    SessionButton {
        id: shutdown

        icon: Config.session.icons.shutdown
        command: Config.session.commands.shutdown
        label: qsTr("Shut down")
        counting: root.counting

        KeyNavigation.up: logout
        KeyNavigation.left: logout
        KeyNavigation.down: hibernate
        KeyNavigation.right: hibernate
    }

    Loader {
        active: Config.paths.sessionGif.trim() !== ""

        sourceComponent: AnimatedImage {
            width: Tokens.sizes.session.button
            height: Tokens.sizes.session.button
            sourceSize.width: width * ((QsWindow.window as QsWindow)?.devicePixelRatio ?? 1)

            playing: visible
            asynchronous: true
            speed: Config.general.sessionGifSpeed
            source: Paths.absolutePath(Config.paths.sessionGif)
            fillMode: AnimatedImage.PreserveAspectFit
        }
    }

    SessionButton {
        id: hibernate

        icon: Config.session.icons.hibernate
        command: Config.session.commands.hibernate
        label: qsTr("Hibernate")
        confirm: false // Nothing is closed

        KeyNavigation.up: shutdown
        KeyNavigation.left: shutdown
        KeyNavigation.down: reboot
        KeyNavigation.right: reboot
    }

    SessionButton {
        id: reboot

        icon: Config.session.icons.reboot
        command: Config.session.commands.reboot
        label: qsTr("Reboot")

        KeyNavigation.up: hibernate
        KeyNavigation.left: hibernate
    }

    component SessionButton: IconButton {
        id: button

        required property list<string> command
        required property string label
        property bool confirm: true
        property bool counting // Down to doing it by itself
        readonly property bool isArmed: counting || root.armed === button

        function run(): void {
            if (confirm && !isArmed) {
                root.armed = button;
                disarm.restart();
                button.forceActiveFocus();
                return;
            }
            root.armed = null;
            if (counting)
                ShutdownTimer.now();
            else
                Quickshell.execDetached(button.command);
        }

        tooltip: counting ? qsTr("Press to shut down now, Escape to cancel") : isArmed ? qsTr("Press again: %1").arg(label) : label

        implicitWidth: Tokens.sizes.session.button
        implicitHeight: Tokens.sizes.session.button

        inactiveColour: isArmed ? Colours.palette.m3error : activeFocus ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer
        inactiveOnColour: isArmed ? Colours.palette.m3onError : activeFocus ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
        radius: pressed ? Tokens.rounding.medium : activeFocus ? Tokens.rounding.extraLarge : Tokens.rounding.largeIncreased
        font: Tokens.font.icon.large
        iconOffset: -caption.implicitHeight / 2
        onClicked: run()
        onActiveFocusChanged: {
            if (activeFocus && !isArmed) {
                root.armed = null;
                if (root.counting && root.ready && button !== shutdown) // Something else was chosen
                    ShutdownTimer.cancel();
            }
        }

        StyledText {
            id: caption

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Tokens.padding.small
            width: parent.width - Tokens.padding.extraSmall * 2
            horizontalAlignment: Text.AlignHCenter
            fontSizeMode: Text.HorizontalFit
            minimumPointSize: 6
            text: button.counting ? qsTr("In %1 s").arg(ShutdownTimer.left) : button.isArmed ? qsTr("Confirm") : button.label
            color: button.onColour
            font: Tokens.font.label.small
        }

        Keys.onEnterPressed: run()
        Keys.onReturnPressed: run()
        Keys.onSpacePressed: run()
        Keys.onEscapePressed: root.visibilities.session = false
        Keys.onPressed: event => {
            if (!Config.session.vimKeybinds)
                return;

            if (event.modifiers & Qt.ControlModifier) {
                if ((event.key === Qt.Key_J || event.key === Qt.Key_N) && KeyNavigation.down) {
                    KeyNavigation.down.focus = true;
                    event.accepted = true;
                } else if ((event.key === Qt.Key_K || event.key === Qt.Key_P) && KeyNavigation.up) {
                    KeyNavigation.up.focus = true;
                    event.accepted = true;
                }
            } else if (event.key === Qt.Key_Tab && KeyNavigation.down) {
                KeyNavigation.down.focus = true;
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
                if (KeyNavigation.up) {
                    KeyNavigation.up.focus = true;
                    event.accepted = true;
                }
            }
        }
    }
}
