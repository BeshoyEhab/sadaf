import QtQuick.Layouts
import Caelestia.Config
import qs.modules.surfaces
import qs.utils

ColumnLayout {
    id: root

    required property PopoverBroker popouts

    width: TextSize.wide(Tokens.sizes.bar.networkWidth)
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
