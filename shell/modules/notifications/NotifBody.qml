import QtQuick
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

// The message. NotifData.bodyMarkup has already been cleaned by NotifRules.js.
StyledText {
    id: root

    required property NotifData notif
    property bool singleLine

    readonly property string message: notif?.bodyText ?? "" // The data goes first when a list is torn down
    readonly property string markup: singleLine ? String(notif?.bodyMarkup ?? "").replace(/(?:<br>)+/g, " ") : notif?.bodyMarkup ?? ""

    // Shown in a hint and not in the card: a card that changes under the pointer
    // moves the link away, which ends the hovering, which moves it back.
    property string address

    signal linkOpened

    textFormat: Text.StyledText
    text: Strings.textDirection(message) === Qt.RightToLeft ? `\u202B${markup}\u202C` : markup
    horizontalAlignment: Strings.textDirection(message) === Qt.RightToLeft ? Text.AlignRight : Text.AlignLeft
    visible: message !== ""
    color: Colours.palette.m3secondary // Neither the title's colour nor the app name's
    linkColor: Colours.palette.m3primary
    font: Tokens.font.body.small
    wrapMode: singleLine ? Text.NoWrap : Text.WrapAtWordBoundaryOrAnywhere
    elide: Text.ElideRight

    onLinkActivated: link => {
        if (Notifs.openLink(link))
            linkOpened();
    }
    onHoveredLinkChanged: {
        if (!hoveredLink)
            return;
        address = hoveredLink; // Kept while the hint fades out
        hint.active = true;
    }

    Loader {
        id: hint

        active: false
        sourceComponent: Tooltip {
            target: root
            hovered: root.hoveredLink !== ""
            text: root.address
            delay: 250
            maxWidth: Math.max(root.width, 320)
        }
    }
}
