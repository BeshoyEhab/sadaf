import qs.modules.nexus
import qs.modules.nexus.common

// Leads to another page that belongs to the same topic. Not a setting, so the search leaves it out.
RowButton {
    id: root

    required property NexusState nState
    required property string place // See NexusState.locate

    trailingIcon: "arrow_forward"
    onClicked: root.nState.visitPlace(place)
}
