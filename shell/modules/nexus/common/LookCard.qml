pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import "../../../services/Looks.js" as Looks

// One look: a picture, its name and what is special about it. One's own can be deleted
StyledRect {
    id: root

    required property string title
    required property string description
    required property string path
    property bool chosen
    property bool own

    signal clicked
    signal applied
    signal deleted

    implicitHeight: content.implicitHeight + Tokens.padding.medium * 2
    radius: Tokens.rounding.large
    color: chosen ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainer
    border.width: chosen ? 2 : 0
    border.color: Colours.palette.m3primary

    FileView {
        id: file

        path: root.path
        blockLoading: true
        watchChanges: true // "Replace it"
        onFileChanged: reload()
    }

    ColumnLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.padding.medium
        spacing: Tokens.spacing.small

        LookPicture {
            id: picture

            Layout.fillWidth: true
            sketch: Looks.sketch(file.text())
        }

        StyledText {
            Accessible.ignored: true // Said by the button
            Layout.fillWidth: true
            text: root.title
            color: root.chosen ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
            font: Tokens.font.title.small
            elide: Text.ElideRight
        }

        StyledText {
            Accessible.ignored: true // Said by the button
            Layout.fillWidth: true
            text: root.description
            color: root.chosen ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.small
            wrapMode: Text.WordWrap
        }
    }

    StateLayer {
        radius: root.radius
        accessibleName: root.title
        Accessible.description: root.description
        onClicked: root.clicked()
    }

    TextButton {
        x: content.x + picture.x + (picture.width - width) / 2
        y: content.y + picture.y + (picture.height - height) / 2
        visible: root.chosen
        type: TextButton.Filled
        isRound: true
        horizontalPadding: Tokens.padding.extraLarge
        verticalPadding: Tokens.padding.small
        disabled: SavedSettings.busy
        text: qsTr("Apply")
        onClicked: root.applied()
    }

    IconButton {
        id: remove

        property bool sure

        visible: root.own
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.padding.small
        icon: "delete"
        type: IconButton.Text
        inactiveOnColour: sure ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
        tooltip: sure ? qsTr("Press again to delete %1").arg(root.title) : qsTr("Delete %1").arg(root.title)
        onClicked: {
            if (sure)
                root.deleted();
            sure = !sure;
        }

        Timer {
            running: remove.sure
            interval: 4000
            onTriggered: remove.sure = false
        }
    }
}
