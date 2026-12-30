pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.components.misc
import qs.services
import qs.utils

// Opens at the mouse (rules.lua), closes when another window is used
Scope {
    id: root

    readonly property ShellScreen targetScreen: Screens.screens.find(s => s.name === Hypr.focusedMonitor?.name) ?? Screens.screens[0] ?? null

    LazyLoader {
        active: Clipboard.opened && root.targetScreen !== null

        FloatingWindow {
            id: win

            screen: root.targetScreen
            title: "Clipboard"
            color: "transparent"
            surfaceFormat.opaque: false
            // As the user left it
            implicitWidth: Math.min(startSize.width, screen.width * 0.95)
            implicitHeight: Math.min(startSize.height, screen.height * 0.95)
            minimumSize: Qt.size(300, 260)
            contentItem.Config.screen: screen.name
            contentItem.Tokens.screen: screen.name

            property size startSize: Qt.size(TextSize.wide(420), TextSize.tall(560))
            property size firstSize // As it opened, which is not a choice of the user

            function keepSize(): void {
                if (width < 300 || height < 260)
                    return;
                if (firstSize.width <= 0)
                    firstSize = Qt.size(width, height);
                else if (width !== firstSize.width || height !== firstSize.height)
                    Clipboard.remember({
                        width,
                        height
                    });
            }

            Component.onCompleted: {
                if (Clipboard.look.width >= 300 && Clipboard.look.height >= 260)
                    startSize = Qt.size(Clipboard.look.width, Clipboard.look.height);
                screen = root.targetScreen;
            }
            Component.onDestruction: keepSize()
            onWidthChanged: resized.restart()
            onHeightChanged: resized.restart()

            Timer {
                id: resized

                interval: 400
                onTriggered: win.keepSize()
            }

            // SUPER+Q
            onVisibleChanged: {
                if (!visible)
                    Clipboard.close();
            }

            Content {
                anchors.fill: parent
            }
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "clipboard"
        description: "Toggle clipboard history"
        onPressed: Clipboard.toggle()
    }
}
