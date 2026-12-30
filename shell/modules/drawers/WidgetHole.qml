import QtQuick
import Quickshell
import qs.modules.surfaces

// A widget in its own window gets the mouse also where the bar's window waits for it: at the
// edges, and beside them on an empty desktop.
Region {
    required property int index
    required property string screenName
    readonly property rect area: SurfaceLayout.windowAreas.filter(a => a.screen === screenName)[index]?.area ?? Qt.rect(0, 0, 0, 0)

    x: area.x
    y: area.y
    width: area.width
    height: area.height
    intersection: Intersection.Combine
}
