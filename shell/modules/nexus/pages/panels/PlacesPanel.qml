pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

// The taskbar and all panels on one map. Nothing is used before "Apply".
PageBase {
    id: root

    property var draft: null
    readonly property var plan: draft ?? PanelPlaces.plan()
    readonly property var places: PanelPlaces.planned(plan)
    readonly property list<string> changed: [...(plan.barEdge !== PanelPlaces.barEdge ? ["bar"] : []), ...PanelPlaces.names.filter(n => places[n] !== PanelPlaces.places[n])]
    readonly property bool waiting: changed.length > 0

    function put(name: string, target: string): void {
        draft = name === "bar" ? PanelPlaces.withBar(plan, target) : PanelPlaces.withMove(plan, name, target);
    }

    readonly property string sized: map.selected
    readonly property var knobTexts: ({
            scale: { icon: "zoom_in", label: qsTr("Scale"), hint: qsTr("Everything in it, text and icons too") },
            widthScale: { icon: "width", label: qsTr("Width"), hint: "" },
            heightScale: { icon: "height", label: qsTr("Height"), hint: "" },
            maxShown: { icon: "format_list_bulleted", label: qsTr("Results shown"), hint: "" }
        })

    title: qsTr("Screen layout")
    Component.onDestruction: PanelSizes.stop()

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            Layout.bottomMargin: Tokens.spacing.small
            text: qsTr("Drag the taskbar and the panels to where you want them, then press Apply. Click a panel to change its size: pull its handles here, or use the sliders below.")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        ConnectedRect {
            Layout.fillWidth: true
            first: true
            last: true
            implicitHeight: content.implicitHeight + Tokens.padding.large * 2

            ColumnLayout {
                id: content

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Tokens.padding.large
                spacing: Tokens.spacing.medium

                PlaceMap {
                    id: map

                    selected: "dashboard"
                    Layout.alignment: Qt.AlignHCenter
                    Layout.fillWidth: true
                    // Low enough that "Apply" is seen without scrolling
                    Layout.maximumWidth: Math.max(320, Math.min(720, (root.flickable.height - 130 - TextSize.tall(110)) * 16 / 9))
                    plan: root.plan
                    changed: root.changed
                    onDropped: (name, target) => root.put(name, target)
                }

                StyledText {
                    Layout.fillWidth: true
                    // Always two lines high, so that nothing moves away under the mouse
                    Layout.minimumHeight: TextSize.tall(34)
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.WordWrap
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.label.small
                    text: {
                        if (!root.waiting)
                            return qsTr("This is how it is now.");
                        const moves = root.changed.map(n => n === "bar" ? qsTr("Taskbar: %1.").arg(PanelPlaces.edgeLabels[root.plan.barEdge]) : qsTr("%1: %2.").arg(PanelPlaces.titles[n]).arg(PanelPlaces.labels[root.places[n]]));
                        return [qsTr("Not used yet."), ...moves].join(" ");
                    }
                }

                RowLayout {
                    spacing: Tokens.spacing.small

                    TextButton {
                        type: TextButton.Text
                        text: qsTr("Usual places")
                        onClicked: root.draft = PanelPlaces.usualPlan(root.plan.barEdge)
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    TextButton {
                        type: TextButton.Text
                        disabled: !root.waiting
                        text: qsTr("Cancel")
                        onClicked: root.draft = null
                    }

                    TextButton {
                        type: TextButton.Filled
                        isRound: true
                        horizontalPadding: Tokens.padding.large
                        disabled: !root.waiting
                        text: qsTr("Apply")
                        onClicked: {
                            PanelPlaces.use(root.plan);
                            root.draft = null;
                        }
                    }
                }
            }
        }

        SectionHeader {
            text: qsTr("Size")
        }

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            Layout.bottomMargin: Tokens.spacing.small
            text: qsTr("Used at once. The panel opens while you change it, so that you see the result.")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        ConnectedRect {
            Layout.fillWidth: true
            Layout.bottomMargin: Tokens.spacing.medium
            first: true
            last: true
            implicitHeight: everything.implicitHeight + Tokens.padding.medium * 2

            RowLayout {
                id: everything

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.small

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("All panels")
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: PanelSizes.all ? qsTr("And the details of the taskbar icons") : qsTr("They have different sizes now")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.label.small
                        wrapMode: Text.WordWrap
                    }
                }

                Repeater {
                    model: 3

                    TextButton {
                        required property int index
                        readonly property string size: ["small", "normal", "large"][index]

                        type: PanelSizes.all === size ? TextButton.Filled : TextButton.Tonal
                        isRound: true
                        horizontalPadding: Tokens.padding.large
                        text: [qsTr("Small"), qsTr("Normal"), qsTr("Large")][index]
                        accessibleName: qsTr("All panels: %1").arg(text)
                        onClicked: {
                            PanelSizes.setAll(size);
                            PanelSizes.show(root.sized);
                        }
                    }
                }
            }
        }

        PlaceRow {
            first: true
            label: qsTr("Panel")
            subtext: PanelSizes.joined && ["sidebar", "utilities"].includes(root.sized) ? qsTr("The sidebar and the utilities are one panel here and share their size") : ""
            value: root.sized
            values: PanelPlaces.names
            names: PanelPlaces.titles
            onPicked: value => map.selected = value
        }

        Repeater {
            model: PanelSizes.knobs(root.sized).length

            SliderRow {
                required property int index
                readonly property string knob: PanelSizes.knobs(root.sized)[index] ?? "scale"
                readonly property var range: PanelSizes.limits(root.sized, knob) ?? [0, 1]
                readonly property real now: PanelSizes.value(root.sized, knob)

                last: index === PanelSizes.knobs(root.sized).length - 1
                icon: root.knobTexts[knob].icon
                label: root.knobTexts[knob].label
                subtext: root.knobTexts[knob].hint
                valueLabel: knob === "maxShown" ? now : Strings.percent(now)
                value: (now - range[0]) / (range[1] - range[0])
                onMoved: v => PanelSizes.set(root.sized, knob, range[0] + v * (range[1] - range[0]))
            }
        }

        TextButton {
            Layout.alignment: Qt.AlignRight
            Layout.topMargin: Tokens.spacing.small
            type: TextButton.Tonal
            isRound: true
            horizontalPadding: Tokens.padding.large
            disabled: PanelSizes.isUsual(root.sized)
            text: qsTr("Usual size")
            onClicked: {
                PanelSizes.show(root.sized);
                PanelSizes.reset(root.sized);
            }
        }

        SectionHeader {
            text: qsTr("Or choose the places from a list")
        }

        PlaceRow {
            first: true
            label: qsTr("Place of the taskbar")
            value: root.plan.barEdge
            values: PanelPlaces.edges
            names: PanelPlaces.edgeLabels
            onPicked: value => root.put("bar", value)
        }

        Repeater {
            model: PanelPlaces.names.length

            PlaceRow {
                required property int index
                readonly property string name: PanelPlaces.names[index]

                last: index === PanelPlaces.names.length - 1
                label: PanelPlaces.titles[name]
                value: root.places[name]
                values: PanelPlaces.placesFor(name)
                names: PanelPlaces.labels
                onPicked: value => root.put(name, value)
            }
        }
    }
}
