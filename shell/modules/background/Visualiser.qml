pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Caelestia.Config
import Caelestia.Internal
import Caelestia.Services
import qs.components
import qs.services

Item {
    id: root

    required property ShellScreen screen
    required property Item wallpaper

    readonly property bool shouldBeActive: Config.background.visualiser.enabled && (!Config.background.visualiser.autoHide || (Hypr.monitorFor(screen)?.activeWorkspace?.toplevels?.values.every(t => t.lastIpcObject?.floating) ?? true)) && !PowerSaver.ecoActive
    property real offset: shouldBeActive ? 0 : screen.height * 0.2

    opacity: shouldBeActive ? 1 : 0

    Loader {
        asynchronous: true
        anchors.fill: parent
        active: root.opacity > 0 && Config.background.visualiser.blur

        sourceComponent: MultiEffect {
            source: root.wallpaper
            maskSource: wrapper
            maskEnabled: true
            blurEnabled: true
            blur: 1
            blurMax: 32
            autoPaddingEnabled: false
        }
    }

    Item {
        id: wrapper

        anchors.fill: parent
        // Only the blur mask reads this layer; without blur it is a wasted
        // screen-sized buffer and an extra pass per frame.
        layer.enabled: root.opacity > 0 && Config.background.visualiser.blur

        Loader {
            asynchronous: true
            anchors.fill: parent
            anchors.topMargin: root.offset
            anchors.bottomMargin: -root.offset

            active: root.opacity > 0

            sourceComponent: Item {
                // 30fps cap: frameTime is SECONDS (see advance() contract in
                // visualiserbars.cpp). Accumulate and advance at most every
                // 1/30s. Halves repaint cost; motion stays smooth.
                // (Flat audio already stops via bars.settled in advance().)
                property real frameAccum: 0

                ServiceRef {
                    service: Audio.cava
                }

                VisualiserBars {
                    id: bars

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Config.border.thickness
                    // Bars reach 40% of the area at most; keep the painted
                    // item to that, on whole pixels (see VisualiserBars::paint).
                    height: Math.round((parent.height - edgeMargin - Config.border.thickness) * 0.4)
                    anchors.leftMargin: GlobalConfig.bar.positioningEdge === 0 ? Visibilities.bars.get(root.screen).exclusiveZone + Tokens.spacing.small * Config.background.visualiser.spacing : Tokens.spacing.small * Config.background.visualiser.spacing
                    readonly property real edgeMargin: GlobalConfig.bar.positioningEdge === 2 ? Visibilities.bars.get(root.screen).exclusiveZone + Tokens.spacing.small * Config.background.visualiser.spacing : Tokens.spacing.small * Config.background.visualiser.spacing

                    values: Audio.cava.values
                    primaryColor: Qt.alpha(Colours.palette.m3primary, 0.7)
                    secondaryColor: Qt.alpha(Colours.palette.m3inversePrimary, 0.7)
                    rounding: Tokens.rounding.medium * Config.background.visualiser.rounding
                    spacing: Tokens.spacing.extraSmall * Config.background.visualiser.spacing
                    centerGap: Config.background.visualiser.centerGap
                    animationDuration: Tokens.anim.durations.normal

                    Behavior on anchors.leftMargin {
                        Anim {}
                    }
                }

                FrameAnimation {
                    running: root.opacity > 0 && !bars.settled
                    onTriggered: {
                        frameAccum += frameTime;
                        if (frameAccum >= 1 / 30) {
                            bars.advance(frameAccum);
                            frameAccum = 0;
                        }
                    }
                }
            }
        }
    }

    Behavior on offset {
        Anim {}
    }

    Behavior on opacity {
        Anim {
            type: Anim.DefaultEffects
        }
    }
}
