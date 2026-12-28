import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    anchors.top: parent.top
    anchors.bottom: parent.bottom

    implicitWidth: layout.implicitWidth + layout.anchors.margins * 2

    ServiceRef {
        service: Cpu
    }

    ServiceRef {
        service: Memory
    }

    ServiceRef {
        service: Storage
    }

    ColumnLayout {
        id: layout

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        Resource {
            icon: "memory"
            label: qsTr("CPU %1")
            value: Cpu.percentage
        }

        Resource {
            icon: "memory_alt"
            label: qsTr("Memory %1")
            value: Memory.percentage
            fgColour: Colours.palette.m3tertiary
        }

        Resource {
            icon: "hard_disk"
            label: qsTr("Storage %1")
            value: Storage.percentage
            fgColour: Colours.palette.m3secondary
        }
    }

    TextMetrics {
        id: widest

        text: qsTr("Memory %1").arg("100%")
        font: Tokens.font.label.small
    }

    component Resource: ColumnLayout {
        id: res

        required property string icon
        required property string label // %1 = the percentage
        required property real value
        property color fgColour: Colours.palette.m3primary

        Layout.minimumWidth: Math.ceil(widest.advanceWidth) // Stays the same while the number changes
        spacing: Tokens.spacing.extraSmall

        CircularProgress {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillHeight: true
            implicitSize: height
            strokeWidth: Tokens.sizes.dashboard.resourceProgressThickness
            value: res.value
            fgColour: res.fgColour

            Behavior on clampedVal {
                Anim {}
            }

            MaterialIcon {
                anchors.centerIn: parent
                text: res.icon
                font: Tokens.font.icon.large
                color: res.fgColour
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: res.label.arg(Strings.percent(res.value))
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.small
        }
    }
}
