import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.modules.nexus.common

// The options of a page that few people change, folded away. A search result inside opens it (Pages.qml).
ColumnLayout {
    id: root

    default property alias options: body.data
    property bool open

    function reveal(): void {
        open = true;
    }

    Layout.fillWidth: true
    Layout.topMargin: Tokens.spacing.largeIncreased
    spacing: Tokens.spacing.medium

    RowButton {
        first: true
        last: true
        icon: "tune"
        text: root.open ? qsTr("Fewer options") : qsTr("More options")
        trailingIcon: root.open ? "expand_less" : "expand_more"
        onClicked: root.open = !root.open
    }

    ColumnLayout {
        id: body

        Layout.fillWidth: true
        visible: root.open
        spacing: Tokens.spacing.extraSmall / 2
    }
}
