import QtQuick
import qs.components.controls
import qs.services
import qs.modules.surfaces

// The last line of a popout: opens its page in Settings.
IconTextButton {
    required property PopoverBroker popouts
    required property string place // See NexusState.openPlace

    type: IconTextButton.Tonal
    text: qsTr("Open settings")
    icon: "settings"
    onClicked: popouts.detachRequested(place)
}
