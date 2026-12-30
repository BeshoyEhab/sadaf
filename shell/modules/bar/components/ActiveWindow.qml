pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services
import qs.utils

Item {
    id: root

    required property var bar
    required property Brightness.Monitor monitor
    property bool vertical: true
    property int maxLength: bar.height * 0.25
    property color colour: Colours.palette.m3primary

    readonly property string windowTitle: {
        const title = Hypr.activeToplevel?.title;
        if (!title)
            return qsTr("Desktop");
        if (Config.bar.activeWindow.compact) {
            // " - " (standard hyphen), " — " (em dash), " – " (en dash)
            const parts = title.split(/\s+[\-\u2013\u2014]\s+/);
            if (parts.length > 1)
                return parts[parts.length - 1].trim();
        }
        return title;
    }

    property Title current: text1
    property bool animateTitleChange: true
    property bool animationsReady: false

    Timer {
        interval: 350
        running: true
        repeat: false
        onTriggered: root.animationsReady = true
    }

    function levenshteinGreaterThan(first: string, second: string, threshold: int): bool {
        if (Math.abs(first.length - second.length) > threshold)
            return true;
        if (first === second)
            return false;

        const rows = first.length;
        const columns = second.length;
        const beyond = threshold + 1;

        let previous = new Array(columns + 1).fill(beyond);
        let current = new Array(columns + 1).fill(beyond);

        for (let j = 0; j <= Math.min(columns, threshold); j++)
            previous[j] = j;

        for (let i = 1; i <= rows; i++) {
            const start = Math.max(1, i - threshold);
            const end = Math.min(columns, i + threshold);

            current[0] = Math.min(i, beyond);
            if (start > 1)
                current[start - 1] = beyond;

            let minDistance = current[0];

            for (let j = start; j <= end; j++) {
                const substitutionCost = first[i - 1] === second[j - 1] ? 0 : 1;
                current[j] = Math.min(current[j - 1] + 1, previous[j] + 1, previous[j - 1] + substitutionCost);
                minDistance = Math.min(minDistance, current[j]);
            }

            if (minDistance > threshold)
                return true;

            if (end < columns)
                current[end + 1] = beyond;

            const swap = previous;
            previous = current;
            current = swap;
        }

        return previous[columns] > threshold;
    }

    clip: true
    readonly property int gap: Tokens.spacing.small
    readonly property real thickness: Math.max(vertical ? icon.implicitWidth : icon.implicitHeight, current.implicitHeight)
    property real length: Math.min(maxLength, (vertical ? icon.implicitHeight : icon.implicitWidth) + current.implicitWidth + gap)

    implicitWidth: vertical ? thickness : length
    implicitHeight: vertical ? length : thickness

    Loader {
        asynchronous: true
        anchors.fill: parent
        active: !Config.bar.activeWindow.showOnHover

        sourceComponent: MouseArea {
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onPositionChanged: {
                const popouts = root.bar.popovers;
                if (popouts.hasCurrent && popouts.currentName !== "activewindow")
                    popouts.hasCurrent = false;
            }
            onClicked: {
                const popouts = root.bar.popovers;
                if (popouts.hasCurrent) {
                    popouts.hasCurrent = false;
                } else {
                    popouts.cancelClose();
                    popouts.currentName = "activewindow";
                    popouts.currentCenter = popouts.centerOf(root, root.bar);
                    popouts.hasCurrent = true;
                }
            }
        }
    }

    MaterialIcon {
        id: icon

        anchors.horizontalCenter: root.vertical ? parent.horizontalCenter : undefined
        anchors.verticalCenter: root.vertical ? undefined : parent.verticalCenter

        animate: true
        text: Icons.getAppCategoryIcon(Hypr.activeToplevel?.lastIpcObject.class, "desktop_windows")
        color: root.colour
    }

    Title {
        id: text1
    }

    Title {
        id: text2
    }

    TextMetrics {
        id: metrics

        text: root.windowTitle
        font: root.Tokens.font.body.builders.small.letterSpacing(1.4).build()
        elide: Qt.ElideRight
        elideWidth: root.maxLength - (root.vertical ? icon.height : icon.width + root.gap)

        onTextChanged: {
            root.animateTitleChange = root.levenshteinGreaterThan(root.current.text, elidedText, 2);
            const next = root.current === text1 ? text2 : text1;
            next.text = elidedText;
            root.current = next;
        }
        onElideWidthChanged: root.current.text = elidedText
    }

    Behavior on length {
        enabled: root.animationsReady
        Anim {}
    }

    component Title: StyledText {
        id: text

        // A title at the side is turned to read along the bar
        readonly property int angle: !root.vertical ? 0 : root.Config.bar.activeWindow.inverted ? 270 : 90

        x: root.vertical ? icon.x + (icon.width - width) / 2 : icon.x + icon.width + root.gap
        y: root.vertical ? icon.y + icon.height + root.gap : (root.height - height) / 2

        font: metrics.font
        color: root.colour
        opacity: root.current === this ? 1 : 0

        transform: [
            Translate {
                x: text.angle === 270 ? -text.implicitWidth + text.implicitHeight : 0
            },
            Rotation {
                angle: text.angle
                origin.x: text.implicitHeight / 2
                origin.y: text.implicitHeight / 2
            }
        ]

        width: root.vertical ? implicitHeight : implicitWidth
        height: root.vertical ? implicitWidth : implicitHeight

        Behavior on opacity {
            enabled: root.animateTitleChange && root.animationsReady
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }
}
