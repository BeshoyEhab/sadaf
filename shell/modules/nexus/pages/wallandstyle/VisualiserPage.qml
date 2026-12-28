import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Music visualiser")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        ToggleRow {
            first: true
            text: qsTr("Music visualiser")
            subtext: qsTr("Bars on the wallpaper that move with the sound")
            checked: Config.background.visualiser.enabled
            onToggled: GlobalConfig.background.visualiser.enabled = checked
        }

        ToggleRow {
            text: qsTr("Hide behind windows")
            subtext: qsTr("Only show it on an empty desktop")
            checked: Config.background.visualiser.autoHide
            onToggled: GlobalConfig.background.visualiser.autoHide = checked
            enabled: Config.background.visualiser.enabled
        }

        ToggleRow {
            text: qsTr("Blur")
            subtext: qsTr("Soften the bars into the wallpaper")
            checked: Config.background.visualiser.blur
            onToggled: GlobalConfig.background.visualiser.blur = checked
            enabled: Config.background.visualiser.enabled
        }

        ToggleRow {
            text: qsTr("Also use the microphone")
            subtext: qsTr("Moves with the sounds around you. The microphone indicator stays on.")
            checked: Config.background.visualiser.mic
            onToggled: GlobalConfig.background.visualiser.mic = checked
            enabled: Config.background.visualiser.enabled
        }

        SliderRow {
            label: qsTr("Rounding")
            valueLabel: `×${Config.background.visualiser.rounding.toFixed(1)}`
            value: Config.background.visualiser.rounding / 2
            enabled: Config.background.visualiser.enabled
            onMoved: v => GlobalConfig.background.visualiser.rounding = v * 2
        }

        SliderRow {
            label: qsTr("Spacing")
            valueLabel: `×${Config.background.visualiser.spacing.toFixed(1)}`
            value: Config.background.visualiser.spacing / 2
            enabled: Config.background.visualiser.enabled
            onMoved: v => GlobalConfig.background.visualiser.spacing = v * 2
        }

        SliderRow {
            label: qsTr("Centre gap")
            subtext: qsTr("Empty space between the left and right halves")
            // 0.8 is the useful ceiling: the gap takes the middle of the width
            // and each half shrinks to (1 - gap) / 2, so 1.0 would leave no bars.
            valueLabel: Strings.percent(Config.background.visualiser.centerGap)
            value: Math.min(Config.background.visualiser.centerGap, 0.8) / 0.8
            enabled: Config.background.visualiser.enabled
            onMoved: v => GlobalConfig.background.visualiser.centerGap = v * 0.8
        }

        StepperRow {
            last: true
            label: qsTr("Number of bars")
            subtext: qsTr("Also for the visualiser in the dashboard")
            value: GlobalConfig.services.visualiserBars
            from: 10
            to: 120
            stepSize: 2
            onMoved: v => GlobalConfig.services.visualiserBars = v
        }
    }
}
