import QtQuick
import QtQuick.Layouts
import qs.modules.bar.components
import qs.services

ActiveWindow {
    property var item
    property var host
    property string orientation: "vertical"

    vertical: orientation === "vertical"
    bar: host
    monitor: Brightness.getMonitorForScreen(host.screen)
    // How long it may get, along the bar
    maxLength: host.activeWindowMaxHeight ?? (host.height * 0.25)
    Layout.fillWidth: true
}
