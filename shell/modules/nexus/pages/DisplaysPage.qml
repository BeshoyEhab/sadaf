import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property list<MenuItem> nightItems: [
        MenuItem {
            text: qsTr("Off")
        },
        MenuItem {
            text: qsTr("Sunset to sunrise")
        },
        MenuItem {
            text: qsTr("Chosen hours")
        },
        MenuItem {
            text: qsTr("Always")
        }
    ]
    readonly property list<string> nightModes: ["off", "sun", "hours", "always"]

    title: qsTr("Displays")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: qsTr("Screens")
        }

        NavRow {
            first: true
            last: true
            icon: "monitor"
            label: qsTr("Arrange screens")
            status: qsTr("Duplicate, extend or use one screen")
            onClicked: root.nState.visit("displays", root, () => Displays.showRequested())
        }

        SectionHeader {
            text: qsTr("Reading")
        }

        LinkRow {
            first: true
            last: true
            nState: root.nState
            icon: "text_fields"
            text: qsTr("Text & contrast")
            subtext: qsTr("Text size and high contrast")
            place: "reading"
        }

        SectionHeader {
            text: qsTr("Night light")
        }

        SelectRow {
            first: true
            label: qsTr("Turn on")
            subtext: !NightLight.available ? qsTr("Needs the hyprsunset package") : NightLight.settings.mode === "sun" && Weather.cc ? qsTr("Warmer colours from %1 to %2").arg(Weather.sunset).arg(Weather.sunrise) : qsTr("Warmer colours, easier on the eyes in the evening")
            menuItems: root.nightItems
            active: root.nightItems[root.nightModes.indexOf(NightLight.settings.mode)]
            onSelected: item => NightLight.set("mode", root.nightModes[root.nightItems.indexOf(item)])
        }

        TextFieldRow {
            visible: NightLight.settings.mode === "hours"
            label: qsTr("From")
            smallField: true
            value: NightLight.settings.from
            validator: timePattern
            onEditingFinished: v => NightLight.set("from", v)
        }

        TextFieldRow {
            visible: NightLight.settings.mode === "hours"
            label: qsTr("To")
            smallField: true
            value: NightLight.settings.to
            validator: timePattern
            onEditingFinished: v => NightLight.set("to", v)
        }

        SliderRow {
            last: true
            label: qsTr("Strength")
            subtext: qsTr("How warm the screen gets. Moving this shows it for a moment.")
            valueLabel: Strings.percent(NightLight.strength)
            value: NightLight.strength
            enabled: NightLight.available
            onMoved: v => NightLight.setStrength(v)
        }


        RegularExpressionValidator {
            id: timePattern

            regularExpression: /([01]?[0-9]|2[0-3]):[0-5][0-9]/
        }

        SectionHeader {
            text: qsTr("Brightness")
        }

        StepperRow {
            first: true
            last: true
            label: qsTr("Brightness step")
            subtext: qsTr("How much one scroll or key press changes, in %")
            value: Math.round(GlobalConfig.services.brightnessIncrement * 100)
            from: 1
            to: 50
            stepSize: 1
            onMoved: v => GlobalConfig.services.brightnessIncrement = v / 100
        }
    }
}
