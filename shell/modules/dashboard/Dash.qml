import "dash"
import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.filedialog
import qs.services
import qs.utils

// Two rows of cards and the music beside them, as arranged in Settings. The rows keep their
// size whatever is in them: the calendar takes what is left, or without it the others share.
GridLayout {
    id: root

    required property DrawerVisibilities visibilities
    required property DashboardState dashState
    required property FileDialog facePicker

    readonly property var wide: DashboardCards.wide.shown
    readonly property var tall: DashboardCards.tall.shown
    readonly property string mediaSide: GlobalConfig.dashboard.mediaSide
    readonly property bool wideBelow: GlobalConfig.dashboard.wideRow === "bottom"
    readonly property real rowWidth: TextSize.wide(Tokens.sizes.dashboard.weatherWidth) + TextSize.wide(Tokens.sizes.dashboard.userWidth) + columnSpacing
    readonly property bool noRows: wide.length === 0 && tall.length === 0

    rowSpacing: Tokens.spacing.medium
    columnSpacing: Tokens.spacing.medium

    GridLayout {
        id: wideRow

        Layout.row: root.wideBelow ? 1 : 0
        Layout.column: 1
        Layout.preferredWidth: root.rowWidth
        Layout.preferredHeight: weather.implicitHeight
        visible: root.wide.length > 0
        columnSpacing: root.columnSpacing

        Rect {
            Layout.column: Math.max(0, root.wide.indexOf("weather"))
            Layout.preferredWidth: TextSize.wide(Tokens.sizes.dashboard.weatherWidth)
            Layout.fillWidth: root.wide.length === 1
            Layout.fillHeight: true
            visible: root.wide.includes("weather")

            radius: Tokens.rounding.extraLarge * 1.5

            SmallWeather {
                id: weather
            }
        }

        Rect {
            Layout.column: Math.max(0, root.wide.indexOf("user"))
            Layout.preferredWidth: TextSize.wide(Tokens.sizes.dashboard.userWidth)
            Layout.fillWidth: root.wide.length === 1
            Layout.fillHeight: true
            visible: root.wide.includes("user")

            radius: Tokens.rounding.extraLarge

            User {
                visibilities: root.visibilities
                facePicker: root.facePicker
            }
        }
    }

    GridLayout {
        id: tallRow

        readonly property bool shared: !root.tall.includes("calendar")

        Layout.row: root.wideBelow ? 0 : 1
        Layout.column: 1
        Layout.preferredWidth: root.rowWidth
        Layout.preferredHeight: calendar.implicitHeight
        visible: root.tall.length > 0
        columnSpacing: root.columnSpacing

        Rect {
            Layout.column: Math.max(0, root.tall.indexOf("dateTime"))
            Layout.preferredWidth: dateTime.implicitWidth
            Layout.fillWidth: tallRow.shared
            Layout.fillHeight: true
            visible: root.tall.includes("dateTime")

            radius: Tokens.rounding.large

            DateTime {
                id: dateTime

                anchors.horizontalCenter: parent.horizontalCenter
            }
        }

        Rect {
            Layout.column: Math.max(0, root.tall.indexOf("calendar"))
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.tall.includes("calendar")

            radius: Tokens.rounding.extraLarge

            Calendar {
                id: calendar

                dashState: root.dashState
            }
        }

        Rect {
            Layout.column: Math.max(0, root.tall.indexOf("resources"))
            Layout.preferredWidth: resources.implicitWidth
            Layout.fillWidth: tallRow.shared
            Layout.fillHeight: true
            visible: root.tall.includes("resources")

            radius: Tokens.rounding.large

            Resources {
                id: resources

                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }

    Rect {
        id: mediaCard

        Layout.row: 0
        Layout.column: root.mediaSide === "left" ? 0 : 2
        Layout.rowSpan: 2
        // Alone it is as wide as a row, or the names of the tabs would not fit
        Layout.preferredWidth: root.noRows ? root.rowWidth : media.implicitWidth
        Layout.preferredHeight: weather.implicitHeight + root.rowSpacing + calendar.implicitHeight
        Layout.fillHeight: true
        visible: root.mediaSide !== "hidden"

        radius: Tokens.rounding.extraLarge * 2

        Media {
            id: media

            anchors.horizontalCenter: parent.horizontalCenter
        }
    }

    StyledText {
        Layout.row: 2
        Layout.column: 1
        Layout.preferredWidth: root.rowWidth
        Layout.topMargin: Tokens.padding.extraLarge
        Layout.bottomMargin: Tokens.padding.extraLarge
        visible: root.noRows && !mediaCard.visible
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: qsTr("All cards are hidden. Choose some in Settings → Panels → Dashboard.")
        color: Colours.palette.m3onSurfaceVariant
    }

    component Rect: StyledRect {
        color: Colours.tPalette.m3surfaceContainer
    }
}
