import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

// The clock of a bar at the top or bottom, in one line
RowLayout {
    id: root

    required property color colour

    spacing: Tokens.spacing.small

    MaterialIcon {
        visible: Config.bar.clock.showIcon
        text: "calendar_month"
        color: root.colour
    }

    StyledText {
        visible: Config.bar.clock.showDate
        text: Time.format("ddd d")
        font: Tokens.font.body.small
        color: root.colour
    }

    Rectangle {
        visible: Config.bar.clock.showDate
        implicitWidth: 1
        implicitHeight: time.implicitHeight * 0.7
        color: Colours.palette.m3outlineVariant
    }

    StyledText {
        id: time

        text: `${Time.hourStr}:${Time.minuteStr}`
        font: Tokens.font.body.builders.small.scale(1.1).build()
        color: root.colour
    }

    Loader {
        Layout.leftMargin: -root.spacing
        asynchronous: true
        active: Config.bar.clock.showSeconds
        visible: active

        // As wide as the widest, so that the bar does not move every second
        sourceComponent: Item {
            implicitWidth: widest.width
            implicitHeight: seconds.implicitHeight

            StyledText {
                id: seconds

                text: `:${Time.secondsStr}`
                font: time.font
                color: root.colour
            }

            TextMetrics {
                id: widest

                font: time.font
                text: ":00"
            }
        }
    }

    StyledText {
        visible: GlobalConfig.services.useTwelveHourClock
        text: Time.amPmStr.toLowerCase()
        font: Tokens.font.body.builders.small.scale(0.9).build()
        color: root.colour
    }
}
