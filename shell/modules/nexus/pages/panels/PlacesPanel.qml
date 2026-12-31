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

    title: qsTr("Screen layout")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            Layout.bottomMargin: Tokens.spacing.small
            text: qsTr("Drag the taskbar and the panels to where you want them. Nothing changes until you press Apply.")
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
            text: qsTr("Or choose from a list")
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
