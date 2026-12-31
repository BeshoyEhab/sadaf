pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

StyledRect {
    id: root

    property bool vertical: true
    readonly property color colour: Colours.palette.m3tertiary
    readonly property int padding: Config.bar.clock.background ? Tokens.padding.medium : 0
    readonly property var font: Tokens.font.body.builders.small.scale(1.1)

    // The empty part of a line above and below its digits: without a background the clock ends
    // where they end, so that the gaps of the bar look even
    readonly property real bearing: Config.bar.clock.background ? 0 : Math.max(0, (hourMetrics.height - hourMetrics.tightBoundingRect.height) / 2)

    function fontFor(text: string, metricWidth: int): font {
        // We don't count seconds for the max width because it changes too often
        const scale = text === "11" ? 1.15 : Math.min(1.05, Math.max(hourMetrics.width, minMetrics.width) / metricWidth);
        return root.font.width(scale * 100).letterSpacing(scale).build();
    }

    implicitWidth: vertical ? Tokens.sizes.bar.innerWidth : row.implicitWidth + root.padding * 2
    implicitHeight: vertical ? layout.implicitHeight + (root.padding - root.bearing) * 2 : Tokens.sizes.bar.innerWidth

    color: Qt.alpha(Colours.tPalette.m3surfaceContainer, Config.bar.clock.background ? Colours.tPalette.m3surfaceContainer.a : 0)
    radius: Tokens.rounding.full

    Loader {
        id: row

        anchors.centerIn: parent
        active: !root.vertical

        sourceComponent: ClockRow {
            colour: root.colour
        }
    }

    ColumnLayout {
        id: layout

        visible: root.vertical
        anchors.centerIn: parent
        // The closer lines of the date move it up a little
        anchors.verticalCenterOffset: Config.bar.clock.showDate && !Config.bar.clock.showIcon ? 2 : 0
        spacing: Tokens.spacing.extraSmall

        Loader {
            Layout.alignment: Qt.AlignHCenter
            asynchronous: true
            active: Config.bar.clock.showIcon
            visible: active

            sourceComponent: MaterialIcon {
                text: "calendar_month"
                color: root.colour
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            visible: Config.bar.clock.showDate

            horizontalAlignment: StyledText.AlignHCenter
            text: Time.format("ddd\nd")
            lineHeight: 0.85
            font: Tokens.font.body.small
            color: root.colour
        }

        Rectangle {
            Layout.fillWidth: true
            visible: Config.bar.clock.showDate
            implicitHeight: 1
            color: Colours.palette.m3outlineVariant
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: Time.hourStr
            font: {
                const scale = text === "11" ? 1.15 : Math.min(1.05, Math.max(hourMetrics.width, minMetrics.width) / hourMetrics.width);
                return root.font.width(scale * 100).letterSpacing(scale).build();
            }
            color: root.colour

            TextMetrics {
                id: hourMetrics

                font: root.font.build()
                text: Time.hourStr
            }
        }

        StyledText {
            Layout.topMargin: -parent.spacing - Tokens.spacing.extraSmall
            Layout.alignment: Qt.AlignHCenter
            text: Time.minuteStr
            font: {
                const scale = text === "11" ? 1.15 : Math.min(1.05, Math.max(hourMetrics.width, minMetrics.width) / minMetrics.width);
                return root.font.width(scale * 100).letterSpacing(scale).build();
            }
            color: root.colour

            TextMetrics {
                id: minMetrics

                font: root.font.build()
                text: Time.minuteStr
            }
        }

        Loader {
            Layout.topMargin: -parent.spacing - Tokens.spacing.extraSmall
            Layout.alignment: Qt.AlignHCenter
            asynchronous: true
            active: root.vertical && Config.bar.clock.showSeconds
            visible: active

            sourceComponent: StyledText {
                // secondsStr tracks the per-second tick internally.
                text: Time.secondsStr
                font: root.fontFor(text, secMetrics.width)
                color: root.colour

                TextMetrics {
                    id: secMetrics

                    font: root.font.build()
                    text: Time.secondsStr
                }
            }
        }

        Loader {
            Layout.topMargin: -parent.spacing - Tokens.spacing.extraSmall
            Layout.alignment: Qt.AlignHCenter
            asynchronous: true
            active: GlobalConfig.services.useTwelveHourClock
            visible: active

            sourceComponent: StyledText {
                text: Time.amPmStr.toLowerCase()
                font: Tokens.font.body.builders.small.scale(0.9).build()
                color: root.colour
            }
        }
    }
}
