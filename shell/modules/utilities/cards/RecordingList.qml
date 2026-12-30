pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.Models
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services
import qs.utils

StyledListView {
    id: root

    required property var props
    required property DrawerVisibilities visibilities

    readonly property int maxRows: 5
    // Measured, not taken from the point size, so it survives font scaling
    readonly property int rowHeight: Math.ceil(metrics.height + Tokens.padding.small)

    // As tall as the recordings, up to maxRows; one row says there are none
    implicitHeight: rowHeight * Math.max(1, Math.min(count, maxRows))
    clip: true

    model: FileSystemModel {
        path: Paths.recsdir
        nameFilters: ["recording_*.mp4"]
        sortReverse: true
    }

    StyledScrollBar.vertical: StyledScrollBar {
        flickable: root
    }

    FontMetrics {
        id: metrics

        font: Tokens.font.body.large
    }

    delegate: RowLayout {
        id: recording

        required property FileSystemEntry modelData
        property string baseName

        anchors.left: root.contentItem.left
        anchors.right: root.contentItem.right
        anchors.rightMargin: Tokens.spacing.small
        height: root.rowHeight
        spacing: Tokens.spacing.extraSmall

        Component.onCompleted: baseName = modelData.baseName

        StyledText {
            Layout.fillWidth: true
            Layout.rightMargin: Tokens.spacing.extraSmall
            text: {
                const time = recording.baseName;
                const matches = time.match(/^recording_(\d{4})(\d{2})(\d{2})_(\d{2})-(\d{2})-(\d{2})/);
                if (!matches)
                    return time;
                const [year, month, day, hour, minute, second] = matches.slice(1).map(Number);
                const date = new Date(year, month - 1, day, hour, minute, second);
                return qsTr("Recording at %1").arg(Qt.formatDateTime(date, Qt.locale()));
            }
            color: Colours.palette.m3onSurfaceVariant
            elide: Text.ElideRight
        }

        IconButton {
            icon: "play_arrow"
            tooltip: qsTr("Play")
            type: IconButton.Text
            onClicked: {
                root.visibilities.utilities = false;
                root.visibilities.sidebar = false;
                Quickshell.execDetached(["app2unit", "--", ...GlobalConfig.general.apps.playback, recording.modelData.path]);
            }
        }

        IconButton {
            icon: "folder"
            tooltip: qsTr("Show in folder")
            type: IconButton.Text
            onClicked: {
                root.visibilities.utilities = false;
                root.visibilities.sidebar = false;
                Quickshell.execDetached(["app2unit", "--", ...GlobalConfig.general.apps.explorer, recording.modelData.path]);
            }
        }

        IconButton {
            icon: "delete_forever"
            tooltip: qsTr("Delete recording")
            type: IconButton.Text
            label.color: Colours.palette.m3error
            stateLayer.color: Colours.palette.m3error
            onClicked: root.props.recordingConfirmDelete = recording.modelData.path
        }
    }

    add: Transition {
        Anim {
            type: Anim.DefaultEffects
            property: "opacity"
            from: 0
            to: 1
        }
    }

    remove: Transition {
        Anim {
            type: Anim.DefaultEffects
            property: "opacity"
            to: 0
        }
    }

    displaced: Transition {
        Anim {
            type: Anim.DefaultEffects
            property: "opacity"
            to: 1
        }
        Anim {
            property: "y"
        }
    }

    StyledText {
        parent: root // Not the scrolled content, which is empty then
        anchors.centerIn: parent
        visible: root.count === 0
        text: qsTr("No recordings yet")
        color: Colours.palette.m3onSurfaceVariant
    }
}
