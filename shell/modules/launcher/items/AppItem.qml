import QtQuick
import Quickshell
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.services
import qs.utils
import qs.modules.launcher.services

Item {
    id: root

    // A DesktopEntry, or a cached preview row ({id, name, comment, icon}) while
    // the app DB is still filling in (Apps.launch resolves the row by id), or an
    // open window or file from Extras, which has a "kind".
    required property var modelData
    required property DrawerVisibilities visibilities

    implicitHeight: TextSize.tall(Tokens.sizes.launcher.itemHeight)

    anchors.left: parent?.left
    anchors.right: parent?.right

    StateLayer {
        accessibleName: root.modelData?.name ?? ""
        Accessible.description: comment.text
        radius: Tokens.rounding.large
        onClicked: {
            Extras.open(root.modelData);
            root.visibilities.launcher = false;
        }
    }

    Item {
        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.medium
        anchors.margins: Tokens.padding.small

        IconImage {
            id: icon

            asynchronous: true
            source: root.modelData?.source ?? Quickshell.iconPath(root.modelData?.icon, "image-missing")
            implicitSize: parent.height * 0.8

            anchors.verticalCenter: parent.verticalCenter
        }

        Item {
            anchors.left: icon.right
            anchors.leftMargin: Tokens.spacing.medium
            anchors.verticalCenter: icon.verticalCenter

            implicitWidth: parent.width - icon.width - favouriteIcon.width
            implicitHeight: name.implicitHeight + comment.implicitHeight

            StyledText {
                id: name

                Accessible.ignored: true // Said by the button
                text: root.modelData?.name ?? ""
                font: Tokens.font.body.medium
            }

            StyledText {
                id: comment

                Accessible.ignored: true // Said by the button
                text: (root.modelData?.comment || root.modelData?.genericName || root.modelData?.name) ?? ""
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant

                elide: Text.ElideRight
                width: root.width - icon.width - favouriteIcon.width - Tokens.padding.medium * 2 - Tokens.spacing.medium

                anchors.top: name.bottom
            }
        }

        Loader {
            id: favouriteIcon

            asynchronous: true
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            active: root.modelData && !root.modelData.kind && Strings.testRegexList(GlobalConfig.launcher.favouriteApps, root.modelData.id)

            sourceComponent: MaterialIcon {
                text: "favorite"
                fill: 1
                color: Colours.palette.m3primary
            }
        }
    }
}
