import QtQuick.Layouts

// One below the other in a bar at the side, side by side in one at the top or bottom
GridLayout {
    required property bool vertical

    columns: vertical ? 1 : -1
    columnSpacing: rowSpacing
}
