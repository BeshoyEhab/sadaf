import QtQuick

Item {
    id: root

    property var item
    property var host
    property string orientation: "vertical"

    readonly property int size: item?.options?.size ?? 16

    implicitWidth: size
    implicitHeight: size
}
