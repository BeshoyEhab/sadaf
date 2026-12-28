pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Caelestia.Config
import qs.components
import qs.components.effects
import qs.services

// The round picture of a notification, with the app's icon in the corner when
// the notification brings its own image. Shared by popups, sidebar and lock screen.
Item {
    id: root

    property string image
    property string appIcon
    property string fallback // Material icon when there is neither
    property int urgency: NotificationUrgency.Normal

    readonly property color background: urgency === NotificationUrgency.Critical ? Colours.palette.m3error : urgency === NotificationUrgency.Low ? Colours.layer(Colours.palette.m3surfaceContainerHighest, 3) : Colours.palette.m3secondaryContainer
    readonly property color foreground: urgency === NotificationUrgency.Critical ? Colours.palette.m3onError : urgency === NotificationUrgency.Low ? Colours.palette.m3onSurface : Colours.palette.m3onSecondaryContainer

    implicitWidth: TokenConfig.sizes.notifs.image
    implicitHeight: TokenConfig.sizes.notifs.image

    ClipRect {
        anchors.fill: parent
        radius: Tokens.rounding.full
        color: root.background

        Loader {
            asynchronous: true
            anchors.centerIn: parent
            sourceComponent: root.image ? imageComp : root.appIcon ? iconComp : symbolComp
        }
    }

    Loader {
        asynchronous: true
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        active: root.appIcon && root.image

        sourceComponent: StyledRect {
            implicitWidth: Tokens.sizes.notifs.badge
            implicitHeight: Tokens.sizes.notifs.badge
            radius: Tokens.rounding.full
            color: root.background

            AppIcon {
                anchors.centerIn: parent
                implicitSize: Math.round(Tokens.sizes.notifs.badge * 0.6)
            }
        }
    }

    Component {
        id: imageComp

        Image {
            source: Qt.resolvedUrl(root.image)
            fillMode: Image.PreserveAspectCrop
            sourceSize: {
                const size = root.width * ((QsWindow.window as QsWindow)?.devicePixelRatio ?? 1);
                return Qt.size(size, size);
            }
            cache: false
            asynchronous: true
            width: root.width
            height: root.height
        }
    }

    Component {
        id: iconComp

        AppIcon {
            implicitSize: Math.round(root.width * 0.6)
        }
    }

    Component {
        id: symbolComp

        MaterialIcon {
            text: root.fallback
            color: root.foreground
            fontStyle: Tokens.font.icon.medium
        }
    }

    component AppIcon: ColouredIcon {
        source: Quickshell.iconPath(root.appIcon)
        colour: root.foreground
        layer.enabled: root.appIcon.endsWith("symbolic")
    }
}
