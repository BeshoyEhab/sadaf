import QtQuick.Layouts
import Caelestia.Config
import qs.modules.surfaces

ColumnLayout {
    id: root

    required property PopoverBroker popouts

    width: Tokens.sizes.bar.networkWidth
    spacing: Tokens.spacing.medium

    FocusTimerView {
        Layout.fillWidth: true
    }

    PopoutSettings {
        Layout.fillWidth: true
        popouts: root.popouts
        place: "focustimer"
    }
}
