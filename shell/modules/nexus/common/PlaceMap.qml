pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services
import qs.utils

// A small picture of the screen with the taskbar and every panel. Each can be dragged; the others
// make room at once. It only tells what was dropped where, the page keeps the plan. The selected
// panel has handles for its size.
Item {
    id: root

    required property var plan // See PanelPlaces.plan
    required property list<string> changed // What is not where it is on the real screen, "bar" for the taskbar

    property string selected // The panel with handles
    property var pulled: null // The handle that is held

    property string held // A panel, "bar" or nothing
    property string target // Where it would land
    property point pointer
    property point grab // From its corner to the mouse

    readonly property var shown: held === "" || target === "" ? plan : held === "bar" ? PanelPlaces.withBar(plan, target) : PanelPlaces.withMove(plan, held, target)
    readonly property string barEdge: shown.barEdge
    readonly property var areas: PanelPlaces.sketch(PanelPlaces.planned(shown), PanelSizes.drawn)
    readonly property var handles: selected === "" || held !== "" ? [] : PanelPlaces.handles(selected, PanelPlaces.planned(shown)[selected], areaOf(selected), PanelSizes.knobs(selected))
    readonly property list<string> choices: held === "" || held === "bar" ? [] : PanelPlaces.placesFor(held)
    readonly property int barSize: TextSize.tall(22)

    signal dropped(name: string, target: string)

    function handleAt(x: real, y: real): var {
        // The corner first; of a side all of it counts, not only the mark in its middle
        const a = selected === "" ? Qt.rect(0, 0, 0, 0) : areaOf(selected);
        return handles.find(h => h.knob === "scale" && Math.hypot(h.x - x, h.y - y) < 16) ?? handles.find(h => h.knob !== "scale" && (h.px ? Math.abs(h.x - x) < 8 && y > a.y && y < a.y + a.height : Math.abs(h.y - y) < 8 && x > a.x && x < a.x + a.width)) ?? null;
    }

    function barAt(edge: string): rect {
        const side = edge === "left" || edge === "right";
        const w = side ? barSize - 4 : width - 8, h = side ? height - 8 : barSize - 4;
        return Qt.rect(edge === "right" ? width - w - 4 : 4, edge === "bottom" ? height - h - 4 : 4, w, h);
    }

    function has(area: rect, x: real, y: real): bool {
        return x >= area.x && y >= area.y && x <= area.x + area.width && y <= area.y + area.height;
    }

    // In the coordinates of the map
    function areaOf(name: string): rect {
        if (name === "bar")
            return barAt(barEdge);
        const a = areas[name];
        return Qt.rect(space.x + a.x * space.width + 1, space.y + a.y * space.height + 1, a.width * space.width - 2, a.height * space.height - 2);
    }

    // The smallest one there, so that nothing is hidden behind a large one
    function nameAt(x: real, y: real): string {
        const size = n => areaOf(n).width * areaOf(n).height;
        return ["bar", ...PanelPlaces.names].filter(n => has(areaOf(n), x, y)).sort((a, b) => size(a) - size(b))[0] ?? "";
    }

    implicitWidth: 640
    implicitHeight: width * 9 / 16

    StyledRect {
        anchors.fill: parent
        radius: Tokens.rounding.medium
        color: Colours.palette.m3surfaceContainerLowest
        border.width: 2
        border.color: Colours.palette.m3outline
    }

    Item {
        id: space

        function gap(edge: string): real {
            return root.barEdge === edge ? root.barSize + 4 : 6;
        }

        anchors.fill: parent
        anchors.leftMargin: gap("left")
        anchors.rightMargin: gap("right")
        anchors.topMargin: gap("top")
        anchors.bottomMargin: gap("bottom")
    }

    // Where the held one can go
    Repeater {
        model: root.choices.length

        StyledRect {
            required property int index
            readonly property string place: root.choices[index] ?? "top-center"
            readonly property var at: PanelPlaces.spot(place)

            x: space.x + at.x * space.width - width * (at.x === 1 ? 1.4 : at.x === 0 ? -0.4 : 0.5)
            y: space.y + at.y * space.height - height * (at.y === 1 ? 1.4 : at.y === 0 ? -0.4 : 0.5)
            z: 4
            width: 10
            height: 10
            radius: Tokens.rounding.full
            color: root.target === place ? Colours.palette.m3primary : Colours.palette.m3surface
            border.width: 2
            border.color: Colours.palette.m3primary
        }
    }

    // Where it lands
    StyledRect {
        readonly property rect area: root.held === "" ? Qt.rect(0, 0, 0, 0) : root.areaOf(root.held)

        visible: root.held !== ""
        x: area.x
        y: area.y
        width: area.width
        height: area.height
        z: 2
        radius: Tokens.rounding.small
        color: "transparent"
        border.width: 2
        border.color: Colours.palette.m3primary
    }

    Repeater {
        model: PanelPlaces.names.length + 1

        StyledRect {
            id: shape

            required property int index
            readonly property string name: ["bar", ...PanelPlaces.names][index]
            readonly property bool isBar: name === "bar"
            readonly property bool held: root.held === name
            readonly property bool different: root.changed.includes(name)
            readonly property rect area: root.areaOf(name)
            readonly property string title: isBar ? qsTr("Taskbar") : PanelPlaces.titles[name]
            readonly property color ink: held ? Colours.palette.m3onPrimaryContainer : different ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSurfaceVariant

            // The taskbar turns on the way, so it hangs by its middle
            x: held ? root.pointer.x - (isBar ? width / 2 : root.grab.x) : area.x
            y: held ? root.pointer.y - (isBar ? height / 2 : root.grab.y) : area.y
            width: area.width
            height: area.height
            z: held ? 5 : isBar ? 0 : 1
            opacity: held ? 0.85 : 1
            radius: Tokens.rounding.small
            color: held ? Colours.palette.m3primaryContainer : different ? Colours.palette.m3tertiaryContainer : Colours.palette.m3surfaceContainerHigh
            border.width: held || different || hover.over === name || root.selected === name ? 2 : 1
            border.color: held || hover.over === name || root.selected === name ? Colours.palette.m3primary : different ? Colours.palette.m3tertiary : Colours.palette.m3outlineVariant

            Behavior on x {
                enabled: !shape.held

                Anim {}
            }

            Behavior on y {
                enabled: !shape.held

                Anim {}
            }

            Column {
                anchors.centerIn: parent
                visible: !shape.isBar

                MaterialIcon {
                    visible: shape.height > TextSize.tall(44) || !caption.visible
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: PanelPlaces.icons[shape.name] ?? ""
                    color: shape.ink
                }

                StyledText {
                    id: caption

                    visible: implicitWidth < shape.width - 8
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: shape.title
                    color: shape.ink
                    font: Tokens.font.label.small
                }
            }

            StyledText {
                visible: shape.isBar
                anchors.centerIn: parent
                rotation: shape.width < shape.height ? -90 : 0
                text: shape.title
                color: shape.ink
                font: Tokens.font.label.small
            }
        }
    }

    Repeater {
        model: root.handles.length

        StyledRect {
            required property int index
            readonly property var at: root.handles[index] ?? null
            readonly property bool corner: at?.knob === "scale"
            readonly property bool upright: !corner && at?.px !== 0

            x: (at?.x ?? 0) - width / 2
            y: (at?.y ?? 0) - height / 2
            z: 6
            width: corner ? 14 : upright ? 8 : 24
            height: corner ? 14 : upright ? 24 : 8
            radius: Tokens.rounding.full
            color: Colours.palette.m3primary
            border.width: 2
            border.color: Colours.palette.m3surfaceContainerLowest
        }
    }

    MouseArea {
        id: hover

        property point start
        property string pressedOn
        property real startValue
        property rect startArea
        readonly property var handle: root.pulled ?? (containsMouse && root.held === "" ? root.handleAt(mouseX, mouseY) : null)
        readonly property string over: handle ? "" : root.held === "" && containsMouse ? root.nameAt(mouseX, mouseY) : ""

        function letGo(): void {
            pressedOn = "";
            root.held = "";
            root.target = "";
            root.pulled = null;
        }

        function pull(x: real, y: real): void {
            const h = root.pulled;
            const grown = h.px ? 1 + (x - start.x) * h.px / startArea.width : 1 + (y - start.y) * h.py / startArea.height;
            PanelSizes.set(root.selected, h.knob, startValue * grown);
        }

        anchors.fill: parent
        z: 10
        hoverEnabled: true
        preventStealing: true
        cursorShape: handle ? (handle.knob === "scale" ? Qt.SizeAllCursor : handle.px ? Qt.SizeHorCursor : Qt.SizeVerCursor) : root.held !== "" ? Qt.ClosedHandCursor : over !== "" ? Qt.OpenHandCursor : Qt.ArrowCursor
        onPressed: event => {
            root.pulled = root.handleAt(event.x, event.y);
            if (root.pulled) {
                start = Qt.point(event.x, event.y);
                startValue = PanelSizes.value(root.selected, root.pulled.knob);
                startArea = root.areaOf(root.selected);
                return;
            }
            pressedOn = root.nameAt(event.x, event.y);
            start = Qt.point(event.x, event.y);
        }
        onPositionChanged: event => {
            if (root.pulled) {
                pull(event.x, event.y);
                return;
            }
            if (pressedOn === "")
                return;
            if (root.held === "") {
                if (Math.hypot(event.x - start.x, event.y - start.y) < 6)
                    return;
                const area = root.areaOf(pressedOn);
                root.grab = Qt.point(start.x - area.x, start.y - area.y);
                root.pointer = start;
                root.held = pressedOn;
            }
            root.pointer = Qt.point(event.x, event.y);
            const x = Math.max(0, Math.min(1, event.x / width)), y = Math.max(0, Math.min(1, event.y / height));
            root.target = root.held === "bar" ? PanelPlaces.nearestEdge(x, y) : PanelPlaces.nearest(root.held, x, y);
        }
        onReleased: {
            const name = root.held, target = root.target;
            // A click selects
            if (!root.pulled && pressedOn !== "" && pressedOn !== "bar")
                root.selected = pressedOn;
            letGo();
            if (name !== "" && target !== "")
                root.dropped(name, target);
        }
        onCanceled: letGo()
    }
}
