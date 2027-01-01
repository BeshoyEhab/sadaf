import "dash"
import "DashFlow.js" as CardFlow
import QtQuick
import Caelestia.Config
import qs.components
import qs.components.filedialog
import qs.services
import qs.utils

// The cards chosen in Settings: two rows with the music beside them, or one column at the side
// of the screen. DashFlow.js says where each of them stands.
Item {
    id: root

    required property DrawerVisibilities visibilities
    required property DashboardState dashState
    required property FileDialog facePicker
    required property bool narrow
    required property real columnWidth
    required property real widthFactor
    required property real heightFactor

    readonly property var flow: {
        const sizes = {
            weatherW: TextSize.wide(Tokens.sizes.dashboard.weatherWidth) * widthFactor,
            userW: TextSize.wide(Tokens.sizes.dashboard.userWidth) * widthFactor,
            dateW: dateTime.implicitWidth,
            resourcesW: usage.implicitWidth,
            mediaW: media.implicitWidth * Math.max(1, widthFactor),
            wideH: weather.implicitHeight * heightFactor,
            tallH: calendar.implicitHeight * heightFactor,
            mediaH: media.leastHeight,
            gap: Tokens.spacing.medium
        };
        const cards = {
            wide: DashboardCards.wide.shown,
            tall: DashboardCards.tall.shown,
            media: GlobalConfig.dashboard.mediaSide,
            wideBelow: GlobalConfig.dashboard.wideRow === "bottom"
        };
        return narrow ? CardFlow.column(sizes, cards, columnWidth) : CardFlow.rows(sizes, cards);
    }
    readonly property bool empty: Object.keys(flow.cards).length === 0

    implicitWidth: flow.width
    implicitHeight: empty ? emptyText.implicitHeight + Tokens.padding.extraLarge * 2 : flow.height

    Card {
        name: "weather"
        radius: Tokens.rounding.extraLarge * 1.5

        SmallWeather {
            id: weather
        }
    }

    Card {
        name: "user"
        radius: Tokens.rounding.extraLarge

        User {
            visibilities: root.visibilities
            facePicker: root.facePicker
        }
    }

    Card {
        name: "dateTime"
        radius: Tokens.rounding.large

        DateTime {
            id: dateTime

            anchors.horizontalCenter: parent.horizontalCenter
        }
    }

    Card {
        name: "calendar"
        radius: Tokens.rounding.extraLarge

        Calendar {
            id: calendar

            dashState: root.dashState
        }
    }

    Card {
        name: "resources"
        radius: Tokens.rounding.large

        Resources {
            id: usage

            anchors.horizontalCenter: parent.horizontalCenter
        }
    }

    Card {
        name: "media"
        radius: Tokens.rounding.extraLarge * 2

        Media {
            id: media

            anchors.horizontalCenter: parent.horizontalCenter
        }
    }

    StyledText {
        id: emptyText

        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        visible: root.empty
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: qsTr("All cards are hidden. Choose some in Settings → Dashboard.")
        color: Colours.palette.m3onSurfaceVariant
    }

    component Card: StyledRect {
        required property string name
        readonly property var place: root.flow.cards[name] ?? null

        visible: place !== null
        x: place?.x ?? 0
        y: place?.y ?? 0
        width: place?.width ?? 0
        height: place?.height ?? 0
        color: Colours.tPalette.m3surfaceContainer
    }
}
