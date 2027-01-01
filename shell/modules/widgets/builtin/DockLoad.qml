import QtQuick
import qs.modules.bar.components

SystemLoad {
    property var item
    property var host
    property string orientation: "vertical"

    vertical: orientation === "vertical"
    visibilities: host.visibilities
}
