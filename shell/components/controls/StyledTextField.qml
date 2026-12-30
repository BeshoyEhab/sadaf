pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Caelestia.Config
import qs.components
import qs.services

TextField {
    id: root

    // A visible box. Search bars draw their own around the field.
    property bool boxed
    // Also the name above the box and the hint or error below it
    property bool formField
    readonly property bool showError: isError && !!errorText
    readonly property real labelSpace: formField ? fieldLabel.implicitHeight + Tokens.spacing.extraSmall : 0
    readonly property real hintSpace: formField && hint.text ? hint.implicitHeight + Tokens.spacing.extraSmall : 0

    property string leadingIcon
    property string trailingIcon
    property string supportingText
    property string errorText
    property bool isError
    property bool emptyIsValid: true
    property var validate // Regex or function
    readonly property bool valid: !validate || (!text && emptyIsValid) || (validate instanceof RegExp ? validate.test(text) : !!validate(text))
    // Upstream compat: upstream StyledTextField (on TextFieldBase) defines
    // verticalPadding/horizontalPadding; this subset extends Qt TextField
    // directly, so expose them explicitly for TextFieldRow.
    property int verticalPadding: Tokens.padding.small
    property int horizontalPadding: Tokens.padding.small

    Accessible.name: placeholderText

    color: Colours.palette.m3onSurface
    // In a form the name stands above the box
    placeholderTextColor: formField ? "transparent" : Colours.palette.m3onSurfaceVariant
    font: Tokens.font.body.small
    renderType: echoMode === TextField.Password ? TextField.QtRendering : TextField.NativeRendering
    cursorVisible: !readOnly

    onTextEdited: isError = false

    leftPadding: formField && leadingIcon ? icon.implicitWidth + Tokens.padding.medium * 2 : boxed || formField ? Tokens.padding.medium : horizontalPadding
    rightPadding: boxed || formField ? Tokens.padding.medium : horizontalPadding
    topPadding: labelSpace + (formField ? Tokens.padding.medium : verticalPadding)
    bottomPadding: hintSpace + (formField ? Tokens.padding.medium : verticalPadding)
    topInset: labelSpace
    bottomInset: hintSpace

    background: StyledRect {
        visible: root.boxed || root.formField
        radius: Tokens.rounding.medium
        color: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)
        border.width: root.activeFocus || root.isError ? 2 : 1
        border.color: root.isError ? Colours.palette.m3error : root.activeFocus ? Colours.palette.m3primary : Colours.palette.m3outline
    }

    StyledText {
        id: fieldLabel

        visible: root.formField
        text: root.placeholderText
        color: root.activeFocus ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
        font: Tokens.font.label.medium
    }

    MaterialIcon {
        id: icon

        visible: root.formField && root.leadingIcon
        x: Tokens.padding.medium
        y: root.topInset + (root.height - root.topInset - root.bottomInset - height) / 2
        text: root.leadingIcon
        color: Colours.palette.m3onSurfaceVariant
        fontStyle: Tokens.font.icon.small
    }

    StyledText {
        id: hint

        visible: root.formField && text
        anchors.bottom: parent.bottom
        width: parent.width
        text: root.showError ? root.errorText : root.supportingText
        color: root.showError ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
        font: Tokens.font.label.small
        elide: Text.ElideRight
    }

    cursorDelegate: StyledRect {
        id: cursor

        property bool disableBlink

        implicitWidth: 2
        color: Colours.palette.m3primary
        radius: Tokens.rounding.large

        Connections {
            function onCursorPositionChanged(): void {
                if (root.activeFocus && root.cursorVisible) {
                    cursor.opacity = 1;
                    cursor.disableBlink = true;
                    enableBlink.restart();
                }
            }

            target: root
        }

        Timer {
            id: enableBlink

            interval: 100
            onTriggered: cursor.disableBlink = false
        }

        Timer {
            running: root.activeFocus && root.cursorVisible && !cursor.disableBlink
            repeat: true
            triggeredOnStart: true
            interval: 500
            onTriggered: parent.opacity = parent.opacity === 1 ? 0 : 1
        }

        Binding {
            when: !root.activeFocus || !root.cursorVisible
            cursor.opacity: 0
        }

        Behavior on opacity {
            Anim {
                type: Anim.StandardSmall
            }
        }
    }

    Behavior on color {
        CAnim {}
    }

    Behavior on placeholderTextColor {
        CAnim {}
    }
}
