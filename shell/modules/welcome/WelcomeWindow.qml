pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.services

Scope {
    id: root

    readonly property ShellScreen targetScreen: Screens.screens.find(s => s.name === Hypr.focusedMonitor?.name) ?? Screens.screens[0] ?? null

    LazyLoader {
        active: Welcome.opened && root.targetScreen !== null

        FloatingWindow {
            id: win

            screen: root.targetScreen
            title: "Welcome" // rules.lua lets it float
            color: "transparent"
            surfaceFormat.opaque: false
            implicitWidth: card.implicitWidth
            implicitHeight: Math.min(card.implicitHeight, screen.height * 0.95)
            contentItem.Config.screen: screen.name
            contentItem.Tokens.screen: screen.name

            // Stays there: following the focus would hide it for a moment, which looks like closing it
            Component.onCompleted: screen = root.targetScreen

            // Closed with SUPER+Q
            onVisibleChanged: {
                if (!visible)
                    Welcome.close();
            }

            WelcomeCard {
                id: card

                anchors.fill: parent
            }
        }
    }

    IpcHandler {
        function open(): void {
            Welcome.open();
        }

        function close(): void {
            Welcome.close();
        }

        function state(): string {
            return Welcome.opened ? "open" : "closed";
        }

        target: "welcome"
    }
}
