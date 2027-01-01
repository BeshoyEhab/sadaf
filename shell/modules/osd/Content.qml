pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    required property Brightness.Monitor monitor
    required property DrawerVisibilities visibilities

    required property real volume
    required property bool muted
    required property real sourceVolume
    required property bool sourceMuted
    required property real brightness
    required property real lengthFactor

    // At the top or bottom the sliders lie next to each other
    readonly property bool upright: PanelPlaces.isSide("osd")
    readonly property real length: Math.round(Tokens.sizes.osd.sliderHeight * lengthFactor)
    readonly property real sliderWidth: upright ? Tokens.sizes.osd.sliderWidth : length * 1.2
    readonly property real sliderHeight: upright ? length : Tokens.sizes.osd.sliderWidth
    readonly property real edgePad: CUtils.clamp(Tokens.padding.large - Config.border.thickness, 0, Tokens.padding.large)

    implicitWidth: layout.implicitWidth + Tokens.padding.large + (upright ? edgePad : Tokens.padding.large)
    implicitHeight: layout.implicitHeight + Tokens.padding.large + (upright ? Tokens.padding.large : edgePad)

    GridLayout {
        id: layout

        anchors.centerIn: parent
        anchors.horizontalCenterOffset: !root.upright ? 0 : PanelPlaces.edge("osd") === "right" ? root.edgePad / 2 : -root.edgePad / 2
        anchors.verticalCenterOffset: root.upright ? 0 : PanelPlaces.edge("osd") === "bottom" ? root.edgePad / 2 : -root.edgePad / 2
        columns: root.upright ? 1 : 3
        rowSpacing: Tokens.spacing.medium
        columnSpacing: Tokens.spacing.medium

        // Speaker volume
        CustomMouseArea {
            scrolls: GlobalConfig.services.scrollSliders

            function onWheel(event: WheelEvent) {
                if (event.angleDelta.y > 0)
                    Audio.incrementVolume();
                else if (event.angleDelta.y < 0)
                    Audio.decrementVolume();
            }

            implicitWidth: root.sliderWidth
            implicitHeight: root.sliderHeight

            FilledSlider {
                Accessible.name: qsTr("Volume")
                anchors.fill: parent
                flat: !root.upright

                icon: Icons.getVolumeIcon(value, root.muted)
                value: root.volume
                to: GlobalConfig.services.maxVolume
                onMoved: Audio.setVolume(value)
            }
        }

        // Microphone volume
        WrappedLoader {
            shouldBeActive: Config.osd.enableMicrophone && (!Config.osd.enableBrightness || !root.visibilities.session)

            sourceComponent: CustomMouseArea {
                scrolls: GlobalConfig.services.scrollSliders

                function onWheel(event: WheelEvent) {
                    if (event.angleDelta.y > 0)
                        Audio.incrementSourceVolume();
                    else if (event.angleDelta.y < 0)
                        Audio.decrementSourceVolume();
                }

                implicitWidth: root.sliderWidth
                implicitHeight: root.sliderHeight

                FilledSlider {
                    Accessible.name: qsTr("Microphone")
                    anchors.fill: parent
                    flat: !root.upright

                    icon: Icons.getMicVolumeIcon(value, root.sourceMuted)
                    value: root.sourceVolume
                    to: GlobalConfig.services.maxVolume
                    onMoved: Audio.setSourceVolume(value)
                }
            }
        }

        // Brightness
        WrappedLoader {
            shouldBeActive: Config.osd.enableBrightness

            sourceComponent: CustomMouseArea {
                scrolls: GlobalConfig.services.scrollSliders

                function onWheel(event: WheelEvent) {
                    const monitor = root.monitor;
                    if (!monitor)
                        return;
                    if (event.angleDelta.y > 0)
                        monitor.setBrightness(monitor.brightness + GlobalConfig.services.brightnessIncrement);
                    else if (event.angleDelta.y < 0)
                        monitor.setBrightness(monitor.brightness - GlobalConfig.services.brightnessIncrement);
                }

                implicitWidth: root.sliderWidth
                implicitHeight: root.sliderHeight

                FilledSlider {
                    Accessible.name: qsTr("Brightness")
                    anchors.fill: parent
                    flat: !root.upright

                    icon: `brightness_${(Math.round(value * 6) + 1)}`
                    value: root.brightness
                    onMoved: root.monitor?.setBrightness(value)
                }
            }
        }
    }

    component WrappedLoader: Loader {
        required property bool shouldBeActive

        asynchronous: true
        Layout.preferredHeight: shouldBeActive || !root.upright ? root.sliderHeight : 0
        Layout.preferredWidth: shouldBeActive || root.upright ? root.sliderWidth : 0
        opacity: shouldBeActive ? 1 : 0
        active: opacity > 0
        visible: active

        Behavior on Layout.preferredHeight {
            Anim {
                type: Anim.Emphasized
            }
        }

        Behavior on Layout.preferredWidth {
            Anim {
                type: Anim.Emphasized
            }
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }
}
