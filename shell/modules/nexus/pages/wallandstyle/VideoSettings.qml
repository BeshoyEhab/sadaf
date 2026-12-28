import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Video wallpapers")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SelectRow {
            first: true
            label: qsTr("Video player")
            subtext: GlobalConfig.background.videoBackend === "qs" ? qsTr("Built in: uses more memory") : qsTr("mpvpaper: uses less memory")
            enabled: Config.background.wallpaperEnabled
            menuItems: [
                MenuItem {
                    text: qsTr("mpvpaper")
                    icon: GlobalConfig.background.videoBackend !== "qs" ? "check" : ""
                    activeIcon: "movie"
                },
                MenuItem {
                    text: qsTr("Built in")
                    icon: GlobalConfig.background.videoBackend === "qs" ? "check" : ""
                    activeIcon: "movie"
                }
            ]
            active: GlobalConfig.background.videoBackend === "qs" ? menuItems[1] : menuItems[0]
            onSelected: {
                GlobalConfig.background.videoBackend = menuItems.indexOf(item) === 1 ? "qs" : "mpvpaper";
            }
        }

        ToggleRow {
            text: qsTr("Stop video when hidden")
            subtext: GlobalConfig.background.videoAutoStop ? qsTr("Saves the most power; the video starts again when you return") : qsTr("Only pauses, and goes on where it was")
            checked: GlobalConfig.background.videoAutoStop
            enabled: Config.background.wallpaperEnabled && GlobalConfig.background.videoBackend !== "qs"
            onToggled: GlobalConfig.background.videoAutoStop = checked
        }

        SelectRow {
            last: true
            label: qsTr("Stop it when")
            subtext: GlobalConfig.background.videoAutoMode === "MAX" ? qsTr("A window is maximised or fullscreen") : GlobalConfig.background.videoAutoMode === "FULL" ? qsTr("A window is fullscreen") : qsTr("Windows cover it completely")
            enabled: Config.background.wallpaperEnabled && GlobalConfig.background.videoBackend !== "qs"
            menuItems: [
                MenuItem {
                    text: qsTr("Covered")
                    icon: GlobalConfig.background.videoAutoMode === "" ? "check" : ""
                },
                MenuItem {
                    text: qsTr("Fullscreen")
                    icon: GlobalConfig.background.videoAutoMode === "FULL" ? "check" : ""
                },
                MenuItem {
                    text: qsTr("Maximised or fullscreen")
                    icon: GlobalConfig.background.videoAutoMode === "MAX" ? "check" : ""
                }
            ]
            active: {
                const m = GlobalConfig.background.videoAutoMode;
                if (m === "FULL") return menuItems[1];
                if (m === "MAX") return menuItems[2];
                return menuItems[0];
            }
            onSelected: {
                const idx = menuItems.indexOf(item);
                GlobalConfig.background.videoAutoMode = idx === 1 ? "FULL" : idx === 2 ? "MAX" : "";
            }
        }
    }
}
