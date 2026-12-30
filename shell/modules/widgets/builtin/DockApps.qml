import QtQuick
import qs.modules.bar.components

AppIcons {
    property var item
    property var host
    property string orientation: "vertical"

    vertical: orientation === "vertical"
    popovers: host.popovers
    space: host instanceof Item ? host : null // A widget window is not one
}
