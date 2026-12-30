import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

// The volume of one app or device: a click on its picture mutes it, the wheel changes it, and
// the line below the slider moves with its sound.
CustomMouseArea {
    id: root

    required property string name
    property string title // What it plays
    property string picture // From the icon theme
    property string symbol: "graphic_eq" // Without one
    property PwNode node
    property bool metered // Not for a microphone: it would have to be opened

    readonly property bool muted: node?.audio?.muted ?? false
    readonly property real volume: node?.audio?.volume ?? 0

    function change(by: real): void {
        Audio.setStreamVolume(node, volume + by);
    }

    function onWheel(event: WheelEvent): void {
        change(event.angleDelta.y > 0 ? GlobalConfig.services.audioIncrement : -GlobalConfig.services.audioIncrement);
    }

    scrolls: GlobalConfig.services.scrollSliders

    implicitWidth: 200
    implicitHeight: line.implicitHeight

    PwNodePeakMonitor {
        id: monitor

        node: root.node
        enabled: root.metered && root.visible && !root.muted
    }

    RowLayout {
        id: line

        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spacing.medium

        Item {
            implicitWidth: TextSize.tall(32)
            implicitHeight: implicitWidth

            StateLayer {
                accessibleName: root.muted ? qsTr("Unmute %1").arg(root.name) : qsTr("Mute %1").arg(root.name)
                radius: Tokens.rounding.small
                onClicked: Audio.setStreamMuted(root.node, !root.muted)
            }

            IconImage {
                visible: root.picture !== ""
                anchors.centerIn: parent
                implicitSize: parent.implicitWidth * 0.75
                source: root.picture
                opacity: root.muted ? 0.35 : 1
            }

            MaterialIcon {
                visible: root.picture === "" || root.muted
                anchors.centerIn: parent
                text: root.muted ? "volume_off" : root.symbol
                color: root.muted ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall

            RowLayout {
                spacing: Tokens.spacing.small

                StyledText {
                    Layout.maximumWidth: root.title ? line.width * 0.4 : line.width
                    text: root.name
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.title
                    textFormat: Text.PlainText
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.small
                    elide: Text.ElideRight
                }

                StyledText {
                    text: root.muted ? qsTr("Muted") : Strings.percent(root.volume)
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.small
                }
            }

            StyledSlider {
                Accessible.name: qsTr("Volume of %1").arg(root.name)
                Layout.fillWidth: true
                // The handle is three times as tall
                Layout.topMargin: implicitHeight - parent.spacing
                Layout.bottomMargin: Layout.topMargin
                implicitHeight: 8
                opacity: root.muted ? 0.4 : 1
                to: Math.max(1, GlobalConfig.services.maxVolume)
                value: root.volume
                onInteraction: position => Audio.setStreamVolume(root.node, position * to)
            }

            StyledRect {
                visible: root.metered
                Layout.fillWidth: true
                implicitHeight: 3
                radius: Tokens.rounding.full
                color: Colours.palette.m3surfaceContainerHighest

                StyledRect {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * (monitor.enabled ? Math.min(1, monitor.peak * root.volume) : 0)
                    radius: parent.radius
                    color: Colours.palette.m3tertiary

                    Behavior on width {
                        NumberAnimation {
                            duration: 80
                        }
                    }
                }
            }
        }
    }
}
