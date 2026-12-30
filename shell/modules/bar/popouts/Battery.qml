pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.surfaces

Column {
    id: root

    required property PopoverBroker popouts

    spacing: Tokens.spacing.medium
    width: TextSize.wide(Tokens.sizes.bar.batteryWidth)

    PopoutHeader {
        width: parent.width
        title: UPower.displayDevice.isLaptopBattery ? qsTr("Battery") : qsTr("Power")
        value: UPower.displayDevice.isLaptopBattery ? Strings.percent(UPower.displayDevice.percentage) : ""
    }

    StyledText {
        width: parent.width
        wrapMode: Text.WordWrap

        function formatSeconds(s: int): string {
            const day = Math.floor(s / 86400);
            const hr = Math.floor(s / 3600) % 24;
            const min = Math.floor(s / 60) % 60;
            if (day > 0)
                return qsTr("%1 d %2 h").arg(day).arg(hr);
            return hr > 0 ? qsTr("%1 h %2 min").arg(hr).arg(min) : qsTr("%1 min").arg(min);
        }

        color: Colours.palette.m3onSurfaceVariant
        text: {
            const b = UPower.displayDevice;
            if (!b.isLaptopBattery)
                return qsTr("No battery found");
            if (UPower.onBattery)
                return b.timeToEmpty > 0 ? qsTr("%1 left").arg(formatSeconds(b.timeToEmpty)) : qsTr("Working out the time left…");
            if (b.timeToFull > 0)
                return qsTr("Full in %1").arg(formatSeconds(b.timeToFull));
            return b.percentage > 0.99 ? qsTr("Fully charged") : qsTr("Plugged in, not charging");
        }
    }

    Loader {
        asynchronous: true
        anchors.horizontalCenter: parent.horizontalCenter

        active: PowerProfiles.degradationReason !== PerformanceDegradationReason.None

        height: active ? ((item as Item)?.implicitHeight ?? 0) : 0

        sourceComponent: StyledRect {
            implicitWidth: child.implicitWidth + Tokens.padding.medium * 2
            implicitHeight: child.implicitHeight + Tokens.padding.large

            color: Colours.palette.m3error
            radius: Tokens.rounding.large

            Column {
                id: child

                anchors.centerIn: parent

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Tokens.spacing.small

                    MaterialIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -font.pointSize / 10

                        text: "warning"
                        color: Colours.palette.m3onError
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Slower than usual")
                        color: Colours.palette.m3onError
                        font: Tokens.font.body.builders.medium.weight(Font.Medium).build()
                    }

                    MaterialIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -font.pointSize / 10

                        text: "warning"
                        color: Colours.palette.m3onError
                    }
                }

                StyledText {
                    anchors.horizontalCenter: parent.horizontalCenter

                    text: qsTr("Reason: %1").arg(PerformanceDegradationReason.toString(PowerProfiles.degradationReason))
                    color: Colours.palette.m3onError
                }
            }
        }
    }

    RowLayout {
        width: parent.width
        spacing: Tokens.spacing.small

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Eco mode")
            }

            StyledText {
                Layout.fillWidth: true
                visible: PowerSaver.ecoActive && !PowerSaver.enabled
                text: qsTr("On, because the battery is low")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
                elide: Text.ElideRight
            }
        }

        StyledSwitch {
            Accessible.name: qsTr("Eco mode")
            checked: PowerSaver.enabled
            onToggled: PowerSaver.enabled = checked
        }
    }

    StyledText {
        width: parent.width
        text: {
            const p = PowerProfiles.profile;
            return qsTr("Speed: %1").arg(p === PowerProfile.PowerSaver ? qsTr("power saver") : p === PowerProfile.Performance ? qsTr("performance") : qsTr("balanced"));
        }
        elide: Text.ElideRight
    }

    StyledRect {
        id: profiles

        property string current: {
            const p = PowerProfiles.profile;
            if (p === PowerProfile.PowerSaver)
                return saver.icon;
            if (p === PowerProfile.Performance)
                return perf.icon;
            return balance.icon;
        }

        anchors.horizontalCenter: parent.horizontalCenter

        implicitWidth: saver.implicitHeight + balance.implicitHeight + perf.implicitHeight + Tokens.padding.medium * 2 + Tokens.spacing.largeIncreased * 2
        implicitHeight: Math.max(saver.implicitHeight, balance.implicitHeight, perf.implicitHeight) + Tokens.padding.small

        color: Colours.tPalette.m3surfaceContainer
        radius: Tokens.rounding.full

        StyledRect {
            id: indicator

            color: Colours.palette.m3primary
            radius: Tokens.rounding.full
            state: profiles.current

            states: [
                State {
                    name: saver.icon

                    Fill {
                        item: saver
                    }
                },
                State {
                    name: balance.icon

                    Fill {
                        item: balance
                    }
                },
                State {
                    name: perf.icon

                    Fill {
                        item: perf
                    }
                }
            ]

            transitions: Transition {
                AnchorAnim {}
            }
        }

        Profile {
            id: saver

            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: Tokens.padding.extraSmall

            profile: PowerProfile.PowerSaver
            icon: "energy_savings_leaf"
            name: qsTr("Power saver")
        }

        Profile {
            id: balance

            anchors.centerIn: parent

            profile: PowerProfile.Balanced
            icon: "balance"
            name: qsTr("Balanced")
        }

        Profile {
            id: perf

            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: Tokens.padding.extraSmall

            profile: PowerProfile.Performance
            icon: "rocket_launch"
            name: qsTr("Performance")
        }
    }

    PopoutSettings {
        width: parent.width
        popouts: root.popouts
        place: "battery"
    }

    component Fill: AnchorChanges {
        required property Item item

        target: indicator
        anchors.left: item.left
        anchors.right: item.right
        anchors.top: item.top
        anchors.bottom: item.bottom
    }

    component Profile: Item {
        required property string icon
        required property int profile
        required property string name

        implicitWidth: icon.implicitHeight + Tokens.padding.small
        implicitHeight: icon.implicitHeight + Tokens.padding.small

        StateLayer {
            accessibleName: parent.name
            radius: Tokens.rounding.full
            color: profiles.current === parent.icon ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
            onClicked: PowerProfiles.profile = parent.profile
        }

        MaterialIcon {
            id: icon

            anchors.centerIn: parent

            text: parent.icon
            fontStyle: Tokens.font.icon.large
            color: profiles.current === text ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
            fill: profiles.current === text ? 1 : 0

            Behavior on fill {
                Anim {
                    type: Anim.DefaultEffects
                }
            }
        }
    }
}
