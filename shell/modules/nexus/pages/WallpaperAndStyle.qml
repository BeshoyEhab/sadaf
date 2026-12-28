pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Components
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.components.images
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property string clockStyleLabel: {
        const style = Config.background.desktopClock.clockStyle;
        if (style === "cookie")
            return qsTr("Cookie (Android)");
        if (style === "analog")
            return qsTr("Analog");
        return qsTr("Digital");
    }

    title: qsTr("Wallpaper & style")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        ClipRect {
            id: wallWrapper

            Layout.alignment: Qt.AlignHCenter
            implicitWidth: {
                const screen = root.nState.screen;
                return implicitHeight / screen.height * screen.width;
            }
            implicitHeight: {
                const screen = root.nState.screen;
                const cWidth = root.cappedWidth;
                return Math.min(Math.round(cWidth * 0.4), cWidth / screen.width * screen.height);
            }

            color: Colours.tPalette.m3surfaceContainer
            radius: Tokens.rounding.large

            Loader {
                anchors.centerIn: parent
                opacity: Config.background.wallpaperEnabled ? 0 : 1
                active: opacity > 0

                sourceComponent: ColumnLayout {
                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: "hide_image"
                        color: Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.extraLarge
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: qsTr("Wallpaper disabled")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.large
                    }
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.SlowEffects
                    }
                }
            }

            Item {
                anchors.fill: parent
                opacity: Config.background.wallpaperEnabled ? 1 : 0

                Behavior on opacity {
                    Anim {
                        type: Anim.SlowEffects
                    }
                }

                Loader {
                    id: wallIndicatorLoader

                    anchors.centerIn: parent

                    opacity: 0
                    active: opacity > 0

                    sourceComponent: StyledRect {
                        implicitWidth: wallLoadingIndicator.implicitSize + Tokens.padding.largeIncreased * 2
                        implicitHeight: wallLoadingIndicator.implicitSize + Tokens.padding.largeIncreased * 2

                        color: Colours.palette.m3primaryContainer
                        radius: Tokens.rounding.full

                        LoadingIndicator {
                            id: wallLoadingIndicator

                            anchors.centerIn: parent
                            containsIcon: true
                            implicitSize: Math.min(wallWrapper.implicitWidth, wallWrapper.implicitHeight) * 0.4
                        }
                    }

                    Behavior on opacity {
                        Anim {
                            type: Anim.DefaultEffects
                        }
                    }
                }

                Timer {
                    id: wallLoadDebounceTimer

                    interval: 100
                    onTriggered: {
                        if (wallImg.status !== Image.Ready)
                            wallIndicatorLoader.opacity = 1;
                    }
                }

                FadeImage {
                    id: wallImg

                    anchors.fill: parent
                    fillMode: {
                        switch (GlobalConfig.background.wallpaperMode) {
                        case "fit": return Image.PreserveAspectFit;
                        case "stretch": return Image.Stretch;
                        default: return Image.PreserveAspectCrop;
                        }
                    }
                    source: Wallpapers.colourSource
                    preventInit: wallIndicatorLoader.opacity > 0
                    fadeOutAnim: Anim.DefaultEffects
                    fadeInAnim: Anim.SlowEffects

                    onSourceChanged: wallLoadDebounceTimer.restart()

                    onStatusChanged: {
                        if (status === Image.Ready) {
                            wallLoadDebounceTimer.stop();
                            wallIndicatorLoader.opacity = 0;
                        }
                    }
                }
            }
        }

        ButtonRow {
            Layout.alignment: Qt.AlignHCenter
            spacing: Tokens.spacing.small

            IconTextButton {
                icon: "wallpaper"
                text: qsTr("Wallpapers")
                font: Tokens.font.body.large
                isRound: true
                shapeMorph: true
                type: IconTextButton.Tonal
                horizontalPadding: Tokens.padding.extraLarge
                verticalPadding: Tokens.padding.medium
                disabled: !Config.background.wallpaperEnabled
                onClicked: root.nState.openSubPage(1) // Wallpaper page
            }

            IconTextButton {
                icon: "palette"
                text: qsTr("Colours")
                font: Tokens.font.body.large
                isRound: true
                shapeMorph: true
                type: IconTextButton.Tonal
                horizontalPadding: Tokens.padding.extraLarge
                verticalPadding: Tokens.padding.medium
                onClicked: root.nState.openSubPage(3) // Colours page
            }
        }

        SectionHeader {
            first: true
            text: qsTr("Wallpaper")
        }

        ToggleRow {
            first: true
            text: qsTr("Show wallpaper")
            checked: Config.background.wallpaperEnabled
            onToggled: GlobalConfig.background.wallpaperEnabled = checked
        }

        SelectRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            label: qsTr("Fit to screen")
            subtext: {
                const m = GlobalConfig.background.wallpaperMode;
                if (m === "fit") return qsTr("The whole picture, maybe with empty edges");
                if (m === "stretch") return qsTr("Fills the screen and may distort the picture");
                return qsTr("Fills the screen and cuts off the edges");
            }
            enabled: Config.background.wallpaperEnabled
            menuItems: [
                MenuItem {
                    text: qsTr("Crop")
                    icon: GlobalConfig.background.wallpaperMode === "crop" ? "check" : ""
                    activeIcon: "crop"
                },
                MenuItem {
                    text: qsTr("Whole picture")
                    icon: GlobalConfig.background.wallpaperMode === "fit" ? "check" : ""
                    activeIcon: "fit_screen"
                },
                MenuItem {
                    text: qsTr("Stretch")
                    icon: GlobalConfig.background.wallpaperMode === "stretch" ? "check" : ""
                    activeIcon: "aspect_ratio"
                }
            ]
            active: {
                const m = GlobalConfig.background.wallpaperMode;
                if (m === "fit") return menuItems[1];
                if (m === "stretch") return menuItems[2];
                return menuItems[0];
            }
            onSelected: {
                const idx = menuItems.indexOf(item);
                GlobalConfig.background.wallpaperMode = idx === 1 ? "fit" : idx === 2 ? "stretch" : "crop";
            }
        }

        ToggleRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            text: qsTr("Change wallpaper automatically")
            subtext: GlobalConfig.background.wallpaperRotation ? qsTr("Every %1 hours").arg(GlobalConfig.background.wallpaperRotationInterval) : qsTr("Off")
            checked: GlobalConfig.background.wallpaperRotation
            onToggled: GlobalConfig.background.wallpaperRotation = checked
        }

        StepperRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            last: true
            label: qsTr("Change every")
            subtext: qsTr("Hours")
            value: GlobalConfig.background.wallpaperRotationInterval
            from: 1
            to: 24
            stepSize: 1
            enabled: GlobalConfig.background.wallpaperRotation
            onMoved: v => GlobalConfig.background.wallpaperRotationInterval = v
        }

        SectionHeader {
            text: qsTr("More")
        }

        NavRow {
            first: true
            icon: "movie"
            label: qsTr("Video wallpapers")
            status: qsTr("Player, and when to stop")
            onClicked: root.nState.openSubPage(6)
        }

        NavRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            icon: "schedule"
            label: qsTr("Desktop clock")
            status: Config.background.desktopClock.enabled ? root.clockStyleLabel : qsTr("Off")
            onClicked: root.nState.openSubPage(4)
        }

        NavRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            last: true
            icon: "graphic_eq"
            label: qsTr("Music visualiser")
            status: Config.background.visualiser.enabled ? qsTr("On") : qsTr("Off")
            onClicked: root.nState.openSubPage(5)
        }

    }
}
