pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Colours")
    isSubPage: true

    readonly property list<string> schemeNames: [
        "dynamic", "catppuccin", "dracula", "everforest",
        "gruvbox", "nord", "oldworld", "onedark",
        "rosepine", "solarized", "tokyonight", "caelestia"
    ]

    readonly property list<string> schemeLabels: [
        "Dynamic", "Catppuccin", "Dracula", "Everforest",
        "Gruvbox", "Nord", "Old World", "One Dark",
        "Rose Pine", "Solarized", "Tokyo Night", "Caelestia"
    ]

    readonly property list<string> schemeSurfacesDark: [
        "#0c0e12", "#1e1e2e", "#282a36", "#2d353b",
        "#282828", "#2e3440", "#1a1614", "#282c34",
        "#191724", "#002b36", "#1a1b26", "#0c0e12"
    ]

    readonly property list<string> schemeSurfacesLight: [
        "#f2f2f7", "#eff1f5", "#282a36", "#fdf6e3",
        "#fbf1c7", "#2e3440", "#1a1614", "#282c34",
        "#faf4ed", "#fdf6e3", "#e1e2e8", "#0c0e12"
    ]

    readonly property list<string> schemePrimariesDark: [
        "#b4c7ed", "#cba6f7", "#bd93f9", "#a7c080",
        "#d79921", "#88c0d0", "#d0b48c", "#61afef",
        "#c4a7e7", "#268bd2", "#7aa2f7", "#b4c7ed"
    ]

    readonly property list<string> schemePrimariesLight: [
        "#3b5b8c", "#8839ef", "#bd93f9", "#5a8f5c",
        "#b57614", "#88c0d0", "#d0b48c", "#61afef",
        "#9b59b6", "#268bd2", "#4569d4", "#b4c7ed"
    ]

    readonly property list<string> schemeSecondariesDark: [
        "#bdc7dc", "#f5c2e7", "#50fa7b", "#dbbc7f",
        "#b8bb26", "#a3be8c", "#8cb89a", "#98c379",
        "#3182ce", "#2aa198", "#9ece6a", "#bdc7dc"
    ]

    readonly property list<string> schemeSecondariesLight: [
        "#757f9a", "#ea76cb", "#50fa7b", "#8a9b6e",
        "#98971a", "#a3be8c", "#8cb89a", "#98c379",
        "#c678dd", "#2aa198", "#7dcfff", "#bdc7dc"
    ]

    readonly property list<string> schemeTertiariesDark: [
        "#eaddff", "#94e2d5", "#ff79c6", "#e67e80",
        "#d3869b", "#b48ead", "#c4927a", "#c678dd",
        "#eb6f92", "#6c71c4", "#bb9af7", "#eaddff"
    ]

    readonly property list<string> schemeTertiariesLight: [
        "#c4a0e8", "#40a02b", "#ff79c6", "#d3869b",
        "#d3869b", "#b48ead", "#c4927a", "#c678dd",
        "#d7827e", "#6c71c4", "#bb9af7", "#eaddff"
    ]

    readonly property list<string> schemeSurfaces: Colours.light ? schemeSurfacesLight : schemeSurfacesDark
    readonly property list<string> schemePrimaries: Colours.light ? schemePrimariesLight : schemePrimariesDark
    readonly property list<string> schemeSecondaries: Colours.light ? schemeSecondariesLight : schemeSecondariesDark
    readonly property list<string> schemeTertiaries: Colours.light ? schemeTertiariesLight : schemeTertiariesDark

    readonly property list<string> variantOrder: [
        "tonalspot", "vibrant", "expressive", "fidelity",
        "fruitsalad", "monochrome", "neutral", "rainbow", "content"
    ]

    readonly property list<string> flavourOrder: [
        "frappe", "latte", "macchiato", "mocha"
    ]

    property string currentScheme: Colours.scheme || "dynamic"
    property string currentVariant: Colours.variant || "tonalspot"
    property string currentFlavour: Colours.flavour || "mocha"
    property bool isCatppuccin: currentScheme === "catppuccin"

    readonly property string precomputeScript: Paths.precomputeVariants

    function shQuote(s: string): string {
        return `'${s.replace(/'/g, `'\\''`)}'`;
    }

    readonly property var variantFallback: [
        { name: "tonalspot", primary: "#b4c7ed", secondary: "#bdc7dc", tertiary: "#eaddff" },
        { name: "vibrant", primary: "#ff6b6b", secondary: "#ffd93d", tertiary: "#6bcb77" },
        { name: "expressive", primary: "#c084fc", secondary: "#f472b6", tertiary: "#fbbf24" },
        { name: "fidelity", primary: "#818cf8", secondary: "#34d399", tertiary: "#fb923c" },
        { name: "fruitsalad", primary: "#4ade80", secondary: "#facc15", tertiary: "#f472b6" },
        { name: "monochrome", primary: "#9ca3af", secondary: "#d1d5db", tertiary: "#6b7280" },
        { name: "neutral", primary: "#a8a29e", secondary: "#d6d3d1", tertiary: "#78716c" },
        { name: "rainbow", primary: "#f43f5e", secondary: "#3b82f6", tertiary: "#22c55e" },
        { name: "content", primary: "#a78bfa", secondary: "#f59e0b", tertiary: "#10b981" }
    ]

    readonly property var flavourFallback: [
        { name: "frappe", surface: "#303446", primary: "#ca9ee6", secondary: "#f5bde6", tertiary: "#a6da95" },
        { name: "latte", surface: "#eff1f5", primary: "#8839ef", secondary: "#ea76cb", tertiary: "#40a02b" },
        { name: "macchiato", surface: "#24273a", primary: "#cba6f7", secondary: "#f5c2e7", tertiary: "#a6da95" },
        { name: "mocha", surface: "#1e1e2e", primary: "#cba6f7", secondary: "#f5c2e7", tertiary: "#94e2d5" }
    ]

    readonly property string activeVariantName: isCatppuccin ? currentFlavour : currentVariant

    property var variantTiles: isCatppuccin ? flavourFallback : variantFallback

    function rebuildVariants() {
        if (isCatppuccin) {
            var fc = Colours.flavourColours;
            if (fc && Object.keys(fc).length > 0) {
                var list = [];
                for (var fi = 0; fi < flavourOrder.length; fi++) {
                    var fn = flavourOrder[fi];
                    var c = fc[fn];
                    if (c) {
                        var t = { name: fn, primary: "#" + (c.primary || "000000"), secondary: "#" + (c.secondary || "000000"), tertiary: "#" + (c.tertiary || "000000") };
                        if (c.surface)
                            t.surface = "#" + c.surface;
                        if (c.onSurface)
                            t.onSurface = "#" + c.onSurface;
                        list.push(t);
                    }
                }
                if (list.length > 0) { variantTiles = list; return; }
            }
            variantTiles = flavourFallback;
        } else {
            var vc = Colours.variantColours;
            if (vc && Object.keys(vc).length > 0) {
                var list = [];
                for (var vi = 0; vi < variantOrder.length; vi++) {
                    var vn = variantOrder[vi];
                    var c = vc[vn];
                    if (c) {
                        var t = { name: vn, primary: "#" + (c.primary || "000000"), secondary: "#" + (c.secondary || "000000"), tertiary: "#" + (c.tertiary || "000000") };
                        if (c.surface)
                            t.surface = "#" + c.surface;
                        if (c.onSurface)
                            t.onSurface = "#" + c.onSurface;
                        list.push(t);
                    }
                }
                if (list.length > 0) { variantTiles = list; return; }
            }
            variantTiles = variantFallback;
        }
    }

    function hexToLuminance(hex) {
        const s = (typeof hex === "string" ? hex : hex.toString()).replace("#", "");
        if (s.length < 6) return 0;
        const r = parseInt(s.slice(0,2), 16) / 255;
        const g = parseInt(s.slice(2,4), 16) / 255;
        const b = parseInt(s.slice(4,6), 16) / 255;
        return 0.299 * r + 0.587 * g + 0.114 * b;
    }

    function clampLuminance(hex, minLum, maxLum) {
        const s = (typeof hex === "string" ? hex : hex.toString()).replace("#", "");
        if (s.length < 6) return Qt.rgba(0.5, 0.5, 0.5, 1);
        let r = parseInt(s.slice(0,2), 16) / 255;
        let g = parseInt(s.slice(2,4), 16) / 255;
        let b = parseInt(s.slice(4,6), 16) / 255;
        let lum = 0.299 * r + 0.587 * g + 0.114 * b;
        if (lum < minLum) {
            const f = (minLum - lum) / (1 - lum || 0.01);
            r = r + (1 - r) * f;
            g = g + (1 - g) * f;
            b = b + (1 - b) * f;
        } else if (lum > maxLum) {
            const f = maxLum / (lum || 0.01);
            r *= f;
            g *= f;
            b *= f;
        }
        return Qt.rgba(r, g, b, 1);
    }

    function hexToColor(h) {
        const c = h.toString().slice(1);
        return Qt.rgba(
            parseInt(c.slice(0,2), 16) / 255,
            parseInt(c.slice(2,4), 16) / 255,
            parseInt(c.slice(4,6), 16) / 255,
            1
        );
    }

    function variantTileBg(primaryHex) {
        const p = hexToColor(primaryHex);
        const base = Colours.palette.m3surfaceContainerLow;
        const w = Colours.light ? 0.5 : 0.65;
        const color = Qt.rgba(
            base.r * w + p.r * (1 - w),
            base.g * w + p.g * (1 - w),
            base.b * w + p.b * (1 - w),
            1
        );
        if (Colours.light) return clampLuminance(color.toString(), 0.55, 1);
        return clampLuminance(color.toString(), 0, 0.25);
    }

    function textOnSurface(hex) {
        const lum = hexToLuminance(hex);
        return lum > 0.4 ? "#1a1a1a" : "#f0f0f0";
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: qsTr("Theme")
        }

        SelectRow {
            first: true
            label: qsTr("Light or dark")
            subtext: {
                const fm = GlobalConfig.services.forceMode;
                if (fm === "light") return qsTr("Always light");
                if (fm === "dark") return qsTr("Always dark");
                return GlobalConfig.services.smartScheme ? qsTr("Follows the wallpaper") : qsTr("Keeps the current one");
            }
            menuItems: [
                MenuItem {
                    text: qsTr("Automatic")
                    icon: GlobalConfig.services.forceMode ? "" : "check"
                    activeIcon: "wallpaper"
                },
                MenuItem {
                    text: qsTr("Light")
                    icon: GlobalConfig.services.forceMode === "light" ? "check" : ""
                    activeIcon: "light_mode"
                },
                MenuItem {
                    text: qsTr("Dark")
                    icon: GlobalConfig.services.forceMode === "dark" ? "check" : ""
                    activeIcon: "dark_mode"
                }
            ]
            active: {
                const fm = GlobalConfig.services.forceMode;
                if (fm === "light") return menuItems[1];
                if (fm === "dark") return menuItems[2];
                return menuItems[0];
            }
            onSelected: {
                const idx = menuItems.indexOf(item);
                GlobalConfig.services.forceMode = idx === 1 ? "light" : idx === 2 ? "dark" : "";
            }
        }

        ToggleRow {
            text: qsTr("Match the wallpaper")
            subtext: qsTr("Choose light or dark and the colour style from each new wallpaper")
            enabled: !GlobalConfig.services.forceMode
            checked: GlobalConfig.services.smartScheme
            onToggled: GlobalConfig.services.smartScheme = checked
        }

        ToggleRow {
            last: true
            text: qsTr("Transparency")
            subtext: GlobalConfig.appearance.highContrast ? qsTr("Off while high contrast is on") : qsTr("Let the wallpaper shine through panels and windows")
            enabled: !GlobalConfig.appearance.highContrast
            checked: Colours.transparency.enabled
            onToggled: GlobalConfig.appearance.transparency.enabled = checked
        }

        SectionHeader {
            text: qsTr("Colour scheme")
        }

        ConnectedRect {
            Layout.fillWidth: true
            first: true
            last: true
            implicitHeight: schemeGrid.implicitHeight + schemeGrid.anchors.margins * 2

            GridLayout {
                id: schemeGrid

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                columns: 4
                rowSpacing: Tokens.spacing.small
                columnSpacing: Tokens.spacing.small

                Repeater {
                    model: root.schemeNames.length

                    Item {
                        required property int index

                        Layout.fillWidth: true
                        Layout.preferredHeight: 72

                        readonly property bool isActive: root.schemeNames[index] === root.currentScheme
                        readonly property string surface: root.schemeSurfaces[index]
                        readonly property string primary: root.schemePrimaries[index]
                        readonly property string secondary: root.schemeSecondaries[index]
                        readonly property string tertiary: root.schemeTertiaries[index]
                        readonly property string schemeLabel: root.schemeLabels[index]
                        readonly property string schemeName: root.schemeNames[index]
                        readonly property string textColor: root.textOnSurface(surface)

                        Rectangle {
                            anchors.fill: parent
                            color: surface
                            radius: Tokens.rounding.medium
                            border.color: isActive ? Colours.palette.m3primary : "transparent"
                            border.width: isActive ? 2 : 0
                        }

                        StateLayer {
                            radius: Tokens.rounding.medium
                            color: textColor
                            accessibleName: schemeLabel
                            onClicked: {
                                Colours.scheme = schemeName;
                                Quickshell.execDetached(["sh", "-c", `caelestia scheme set -n ${root.shQuote(schemeName)} --notify && python3 ${root.shQuote(root.precomputeScript)}`]);
                            }
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 4

                            Row {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 4

                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    color: primary
                                }
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    color: secondary
                                }
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    color: tertiary
                                }
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: schemeLabel
                                color: textColor
                                font.pixelSize: Tokens.font.label.small.pixelSize
                                font.weight: isActive ? Font.Bold : Font.Normal
                            }
                        }
                    }
                }
            }
        }

        SectionHeader {
            text: qsTr("Colour style")
        }

        ConnectedRect {
            Layout.fillWidth: true
            first: true
            last: true
            implicitHeight: variantGrid.implicitHeight + variantGrid.anchors.margins * 2

            GridLayout {
                id: variantGrid

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                columns: 4
                rowSpacing: Tokens.spacing.small
                columnSpacing: Tokens.spacing.small

                Repeater {
                    model: root.variantTiles

                    Item {
                        required property var modelData
                        required property int index

                        Layout.fillWidth: true
                        Layout.preferredHeight: 72

                        readonly property string vName: modelData.name
                        readonly property string vLabel: vName.charAt(0).toUpperCase() + vName.slice(1)
                        readonly property string vPrimary: modelData.primary
                        readonly property string vSecondary: modelData.secondary
                        readonly property string vTertiary: modelData.tertiary
                        readonly property bool isActive: vName === root.activeVariantName
                        readonly property string vSurface: modelData.surface
                            ? modelData.surface
                            : root.variantTileBg(isActive ? Colours.palette.m3primary.toString() : vPrimary).toString()
                        readonly property color borderColor: isActive ? Colours.palette.m3primary : "transparent"
                        readonly property string textColor: modelData.onSurface ? modelData.onSurface : root.textOnSurface(vSurface)

                        Rectangle {
                            anchors.fill: parent
                            color: vSurface
                            radius: Tokens.rounding.medium
                            border.color: borderColor
                            border.width: isActive ? 2 : 0
                        }

                        StateLayer {
                            radius: Tokens.rounding.medium
                            color: textColor
                            accessibleName: vLabel
                            onClicked: {
                                if (root.isCatppuccin) {
                                    Colours.flavour = vName;
                                    Quickshell.execDetached(["sh", "-c", `caelestia scheme set -f ${root.shQuote(vName)} --notify && python3 ${root.shQuote(root.precomputeScript)}`]);
                                } else {
                                    Colours.variant = vName;
                                    Quickshell.execDetached(["sh", "-c", `caelestia scheme set -v ${root.shQuote(vName)} --notify && python3 ${root.shQuote(root.precomputeScript)}`]);
                                }
                            }
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 4

                            Row {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 4

                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    color: vPrimary
                                }
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    color: vSecondary
                                }
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    color: vTertiary
                                }
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: vLabel
                                color: textColor
                                font.pixelSize: Tokens.font.label.small.pixelSize
                                font.weight: isActive ? Font.Bold : Font.Normal
                            }
                        }
                    }
                }
            }
        }

        Component.onCompleted: {
            root.rebuildVariants();
            Quickshell.execDetached(["sh", "-c", `python3 ${root.shQuote(root.precomputeScript)}`]);
        }

        Connections {
            target: Colours
            function onVariantColoursChanged() { root.rebuildVariants(); }
            function onFlavourColoursChanged() { root.rebuildVariants(); }
        }
    }
}
