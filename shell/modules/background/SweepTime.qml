import QtQuick
import qs.services

// The time for hands that glide. It moves them by a third of a pixel at the tip of the second
// hand, which looks continuous and draws less often than every frame of the screen.
Timer {
    id: root

    required property real size // Of the clock face
    property bool active: true
    property date now: new Date()

    readonly property real second: now.getSeconds() + now.getMilliseconds() / 1000
    readonly property real minute: now.getMinutes() + second / 60
    readonly property int hours: now.getHours() % 12
    readonly property real hour: hours + minute / 60

    interval: Math.max(16, Math.min(100, 7000 / Math.max(1, size)))
    running: active && DesktopView.visible
    repeat: true
    triggeredOnStart: true
    onTriggered: now = new Date()
}
