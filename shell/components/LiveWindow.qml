import QtQuick
import Quickshell.Wayland

// A live picture of a window. The compositor ends it for good when one picture fails, which
// happens while a window changes its size. Then this starts it again.
ScreencopyView {
    id: root

    required property var source
    property bool restarting

    captureSource: restarting ? null : source

    Timer {
        interval: 300
        repeat: true
        running: root.source !== null && root.visible && !root.hasContent
        onTriggered: {
            root.restarting = true;
            root.restarting = false;
        }
    }
}
