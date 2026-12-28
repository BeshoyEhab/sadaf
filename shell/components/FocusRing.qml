import QtQuick

// Shows which control the keyboard is on
Rectangle {
    id: root

    property bool shown
    property color ringColour

    anchors.fill: parent
    visible: shown
    color: "transparent"
    border.width: 3
    border.color: ringColour
}
