import QtQuick

MouseArea {
    property int scrollAccumulatedY: 0
    // Off: the wheel goes to what lies below
    property bool scrolls: true

    function onWheel(event: WheelEvent): void {
    }

    onWheel: event => {
        if (!scrolls) {
            event.accepted = false;
            return;
        }

        // Update accumulated scroll
        if (Math.sign(event.angleDelta.y) !== Math.sign(scrollAccumulatedY))
            scrollAccumulatedY = 0;
        scrollAccumulatedY += event.angleDelta.y;

        // Trigger handler and reset if above threshold
        if (Math.abs(scrollAccumulatedY) >= 120) {
            onWheel(event);
            scrollAccumulatedY = 0;
        }
    }
}
