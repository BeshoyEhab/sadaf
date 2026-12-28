pragma Singleton

import QtQuick

QtObject {
    id: root

    // Same order as PageCompRegistry; tests/settings_search_rows.py compares the names
    readonly property list<var> pages: [
        {
            id: "style",
            label: qsTr("Wallpaper & style"),
            icon: "palette",
            description: qsTr("Pictures, colours, clock and visualiser"),
            category: "appearance",
            keywords: "theme font transparency light dark mode video music rotation slideshow scheme"
        },
        {
            id: "displays",
            label: qsTr("Displays"),
            icon: "monitor",
            description: qsTr("Screens, night light, brightness"),
            category: "devices",
            keywords: "monitor screen resolution duplicate extend projector second"
        },
        {
            id: "network",
            label: qsTr("Network"),
            icon: "wifi",
            description: qsTr("Wi-Fi, ethernet, VPN"),
            category: "devices",
            keywords: "wifi internet dns ip address saved hidden"
        },
        {
            id: "bluetooth",
            label: qsTr("Bluetooth"),
            icon: "bluetooth",
            description: qsTr("Devices and pairing"),
            category: "devices",
            noFill: true,
            keywords: "headphones mouse keyboard connected pair"
        },
        {
            id: "audio",
            label: qsTr("Sound"),
            icon: "volume_up",
            description: qsTr("Volume, devices, media player"),
            category: "devices",
            keywords: "audio speaker microphone mic input output lyrics"
        },
        {
            id: "panels",
            label: qsTr("Panels"),
            icon: "dock_to_bottom",
            description: qsTr("Taskbar, dashboard, launcher, sidebar"),
            category: "shell",
            keywords: "bar workspaces clock tray utilities hover shortcuts widgets"
        },
        {
            id: "notifications",
            label: qsTr("Notifications"),
            icon: "notifications",
            description: qsTr("Messages, popups, focus timer"),
            category: "shell",
            keywords: "toast do not disturb silence pomodoro break"
        },
        {
            id: "apps",
            label: qsTr("Apps"),
            icon: "apps",
            description: qsTr("Default apps, favourites, hidden apps"),
            category: "shell",
            keywords: "terminal browser favorites"
        },
        {
            id: "power",
            label: qsTr("Power & lock"),
            icon: "lock",
            description: qsTr("Screen lock, sleep, battery, eco mode"),
            category: "system",
            keywords: "idle suspend timeout password charge limit hibernate saver"
        },
        {
            id: "region",
            label: qsTr("Language & region"),
            icon: "globe",
            description: qsTr("Weather place, clock format"),
            category: "system",
            keywords: "locale location city time 12-hour 24-hour"
        },
        {
            id: "updates",
            label: qsTr("Updates"),
            icon: "update",
            description: qsTr("What is new, undo"),
            category: "system",
            keywords: "upgrade version repository check"
        },
        {
            id: "plugins",
            label: qsTr("Plugins"),
            icon: "extension",
            description: qsTr("Extra tools"),
            category: "system",
            keywords: "extension install start stop login autostart copyq emote pyprland wayscriber easyeffects tesseract"
        },
        {
            id: "advanced",
            label: qsTr("Advanced"),
            icon: "tune",
            description: qsTr("Refresh times, graphics card"),
            category: "system",
            keywords: "gpu poll interval services performance"
        },
        {
            id: "about",
            label: qsTr("About"),
            icon: "info",
            description: qsTr("Version, system, credits"),
            category: "system",
            keywords: "information license"
        }
    ]
}
