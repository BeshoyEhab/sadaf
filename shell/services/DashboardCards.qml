pragma Singleton

import QtQuick
import Quickshell

// The cards of the dashboard's first tab. They do not change rows: weather and user are
// flat and wide, the others tall and narrow, and mixed they would leave holes.
Singleton {
    readonly property DashboardRow wide: DashboardRow {
        names: ({
                weather: qsTr("Weather"),
                user: qsTr("You and your system")
            })
    }
    readonly property DashboardRow tall: DashboardRow {
        names: ({
                dateTime: qsTr("Date and time"),
                calendar: qsTr("Calendar"),
                resources: qsTr("Usage")
            })
    }
}
