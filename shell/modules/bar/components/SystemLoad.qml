pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.components.controls
import qs.services
import qs.utils

// How busy the processor and the memory are. A click opens the details in the dashboard.
StyledRect {
    id: root

    required property DrawerVisibilities visibilities
    property bool vertical: true

    readonly property real padding: Tokens.padding.medium
    readonly property real thickness: Tokens.sizes.bar.innerWidth

    implicitWidth: vertical ? thickness : layout.implicitWidth + padding * 2
    implicitHeight: vertical ? layout.implicitHeight + padding * 2 : thickness
    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.full

    ServiceRef {
        service: Cpu
    }

    ServiceRef {
        service: Memory
    }

    TextMetrics {
        id: widest

        text: "100%"
        font: Tokens.font.label.medium
    }

    StateLayer {
        radius: root.radius
        accessibleName: qsTr("System load: processor %1, memory %2").arg(Strings.percent(Cpu.percentage)).arg(Strings.percent(Memory.percentage))
        onClicked: root.visibilities.toggleDashboard("performance")
    }

    StatusLine {
        id: layout

        anchors.centerIn: parent
        vertical: root.vertical
        rowSpacing: Tokens.spacing.small

        Meter {
            icon: "memory"
            value: Cpu.percentage
            colour: Colours.palette.m3primary
        }

        Meter {
            icon: "memory_alt"
            value: Memory.percentage
            colour: Colours.palette.m3tertiary
        }
    }

    component Meter: RowLayout {
        id: meter

        required property string icon
        required property real value
        required property color colour

        spacing: Tokens.spacing.extraSmall

        CircularProgress {
            implicitSize: Math.round(root.thickness * 0.62)
            strokeWidth: 3
            spacing: 2
            value: meter.value
            // Red when there is hardly anything left
            fgColour: meter.value > 0.9 ? Colours.palette.m3error : meter.colour

            MaterialIcon {
                anchors.centerIn: parent
                text: meter.icon
                color: Colours.palette.m3onSurfaceVariant
                fontStyle: Tokens.font.icon.builders.small.scale(0.75).build()
            }

            Behavior on value {
                Anim {
                    type: Anim.SlowEffects
                }
            }
        }

        StyledText {
            Accessible.ignored: true // Said by the button
            Layout.preferredWidth: Math.ceil(widest.advanceWidth) // Stays the same while the number changes
            visible: !root.vertical
            text: Strings.percent(meter.value)
            color: Colours.palette.m3onSurface
            font: Tokens.font.label.medium
        }
    }
}
