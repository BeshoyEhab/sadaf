pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services

// What plays at the moment; takes no space while nothing does. A click opens the player in the
// dashboard, the middle button pauses, the right one goes on to the next piece.
StyledRect {
    id: root

    required property DrawerVisibilities visibilities
    property bool vertical: true

    readonly property var player: Players.active
    readonly property bool shown: (player?.trackTitle ?? "") !== ""
    readonly property string title: [player?.trackTitle, player?.trackArtist].filter(t => t).join(" • ")
    readonly property real padding: Tokens.padding.medium
    readonly property real thickness: Tokens.sizes.bar.innerWidth
    readonly property real longest: Tokens.sizes.bar.innerWidth * 5

    visible: shown
    implicitWidth: !shown ? 0 : vertical ? thickness : icon.implicitWidth + label.anchors.leftMargin + label.width + padding * 2
    implicitHeight: !shown ? 0 : vertical ? icon.implicitHeight + padding * 2 : thickness
    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.full

    StateLayer {
        radius: root.radius
        accessibleName: qsTr("Playing: %1").arg(root.title)
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: event => {
            if (event.button === Qt.MiddleButton)
                root.player?.togglePlaying();
            else if (event.button === Qt.RightButton)
                root.player?.next();
            else
                root.visibilities.toggleDashboard("media");
        }
    }

    MaterialIcon {
        id: icon

        x: root.vertical ? (root.width - width) / 2 : root.padding
        anchors.verticalCenter: parent.verticalCenter
        animate: true
        text: root.player?.isPlaying ? "music_note" : "pause"
        color: Colours.palette.m3primary
    }

    StyledText {
        id: label

        Accessible.ignored: true // Said by the button
        anchors.left: icon.right
        anchors.leftMargin: Tokens.spacing.extraSmall
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.vertical
        width: Math.min(implicitWidth, root.longest)
        elide: Text.ElideRight
        textFormat: Text.PlainText // From any website
        text: root.title
        color: Colours.palette.m3onSurface
        font: Tokens.font.label.medium
    }
}
