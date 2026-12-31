pragma Singleton

import QtQuick

QtObject {
    id: root

    readonly property var categories: ({
            look: qsTr("Look"),
            desktop: qsTr("Desktop"),
            devices: qsTr("Devices"),
            system: qsTr("System")
        })

    // Same order as PageCompRegistry; tests/settings_search_rows.py compares the names
    readonly property list<var> pages: [
        {
            id: "looks",
            label: qsTr("Looks"),
            icon: "style",
            description: qsTr("Ready-made ones and your own"),
            category: "look",
            keywords: "layout preset theme style caelestia end4 illogical impulse fancy focus work"
        },
        {
            id: "style",
            label: qsTr("Wallpaper & colours"),
            icon: "palette",
            description: qsTr("Pictures, videos, light or dark"),
            category: "look",
            keywords: "theme transparency mode video rotation slideshow scheme style"
        },
        {
            id: "clock",
            label: qsTr("Clock & visualiser"),
            icon: "schedule",
            description: qsTr("On the wallpaper"),
            category: "look",
            keywords: "desktop music bars analog digital cookie quote font"
        },
        {
            id: "reading",
            label: qsTr("Text & contrast"),
            icon: "text_fields",
            description: qsTr("Easier to read"),
            category: "look",
            keywords: "text size font large accessibility"
        },
        {
            id: "taskbar",
            label: qsTr("Taskbar"),
            icon: "dock_to_bottom",
            description: qsTr("Position, parts, arrange widgets"),
            category: "desktop",
            keywords: "bar panels tray clock status icons widgets"
        },
        {
            id: "places",
            label: qsTr("Screen layout"),
            icon: "dashboard_customize",
            description: qsTr("Taskbar and panels on one map"),
            category: "desktop",
            keywords: "where it opens place position edge corner arrange map move panels bar"
        },
        {
            id: "workspaces",
            label: qsTr("Workspaces & overview"),
            icon: "workspaces",
            description: qsTr("Indicators and Super+Tab"),
            category: "desktop",
            keywords: "bar panels numbers labels"
        },
        {
            id: "launcher",
            label: qsTr("Launcher"),
            icon: "search",
            description: qsTr("Results, files, typing mistakes"),
            category: "desktop",
            keywords: "apps panels start menu"
        },
        {
            id: "dashboard",
            label: qsTr("Dashboard"),
            icon: "dashboard",
            description: qsTr("Tabs, cards and their order"),
            category: "desktop",
            keywords: "panels performance media weather calendar"
        },
        {
            id: "side",
            label: qsTr("Side panels"),
            icon: "dock_to_right",
            description: qsTr("Sidebar, quick toggles, utilities"),
            category: "desktop",
            keywords: "panels hover recorder fullscreen"
        },
        {
            id: "notifications",
            label: qsTr("Notifications"),
            icon: "notifications",
            description: qsTr("Popups, do not disturb"),
            category: "desktop",
            keywords: "toast message silence mute"
        },
        {
            id: "focustimer",
            label: qsTr("Focus timer"),
            icon: "timer",
            description: qsTr("Work and break lengths"),
            category: "desktop",
            keywords: "pomodoro"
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
            id: "displays",
            label: qsTr("Displays"),
            icon: "monitor",
            description: qsTr("Screens, night light, brightness"),
            category: "devices",
            keywords: "monitor screen resolution duplicate extend projector second"
        },
        {
            id: "power",
            label: qsTr("Power & lock"),
            icon: "lock",
            description: qsTr("Screen lock, sleep, battery, eco mode"),
            category: "devices",
            keywords: "idle suspend timeout password charge limit hibernate saver"
        },
        {
            id: "apps",
            label: qsTr("Apps"),
            icon: "apps",
            description: qsTr("Default apps, favourites, hidden apps"),
            category: "system",
            keywords: "terminal browser favorites"
        },
        {
            id: "keyboard",
            label: qsTr("Keyboard shortcuts"),
            icon: "keyboard",
            description: qsTr("See all of them"),
            category: "system",
            keywords: "keys keybinds hotkeys"
        },
        {
            id: "region",
            label: qsTr("Time & region"),
            icon: "globe",
            description: qsTr("Clock format, weather place"),
            category: "system",
            keywords: "locale location city language 12-hour 24-hour"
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
            id: "backup",
            label: qsTr("Backup & sharing"),
            icon: "settings_backup_restore",
            description: qsTr("Save, restore and share settings"),
            category: "system",
            keywords: "export import theme look rice file copy"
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
            id: "about",
            label: qsTr("About & advanced"),
            icon: "info",
            description: qsTr("Version, credits, refresh times"),
            category: "system",
            keywords: "welcome first start information license gpu poll interval services performance"
        }
    ]
}
