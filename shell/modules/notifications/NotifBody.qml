import QtQuick
import Caelestia.Config
import qs.components
import qs.services
import qs.utils

// The message. NotifData.bodyMarkup has already been cleaned by NotifRules.js.
StyledText {
    id: root

    required property NotifData notif
    property bool singleLine

    readonly property string message: notif?.bodyText ?? "" // The data goes first when a list is torn down
    readonly property string markup: singleLine ? String(notif?.bodyMarkup ?? "").replace(/(?:<br>)+/g, " ") : notif?.bodyMarkup ?? ""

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
}
