// Not a singleton: importing a module compiles all of its singletons, and with
// this one every settings page, at each start of the shell.

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus.common
import qs.modules.nexus.pages
import qs.modules.nexus.pages.apps
import qs.modules.nexus.pages.audio
import qs.modules.nexus.pages.bluetooth
import qs.modules.nexus.pages.network
import qs.modules.nexus.pages.panels
import qs.modules.nexus.pages.services
import qs.modules.nexus.pages.wallandstyle
import qs.modules.nexus.pages.panels.taskbar

QtObject {
    id: root

    readonly property list<Component> pageComps: [
        // Same order as PageRegistry. Within a page the place is the number for openSubPage().
        // Look
        Component {
            StackPage {
                Component {
                    LooksPage {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    WallpaperAndStyle {}
                }
                Component {
                    WallpaperSelect {}
                }
                Component {
                    WallpaperCategory {}
                }
                Component {
                    ColourSelect {}
                }
                Component {
                    VideoSettings {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    DesktopExtras {}
                }
                Component {
                    ClockSettings {}
                }
                Component {
                    VisualiserPage {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    ReadingPage {}
                }
            }
        },

        // Desktop
        Component {
            StackPage {
                Component {
                    TaskbarPanel {}
                }
                Component {
                    BarActiveWindow {}
                }
                Component {
                    BarTray {}
                }
                Component {
                    BarStatusIcons {}
                }
                Component {
                    BarClock {}
                }
                Component {
                    BarApps {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    PlacesPanel {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    WorkspacesPanel {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    LauncherPanel {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    DashboardPanel {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    SidePanels {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    NotificationsPage {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    FocusTimerPage {}
                }
            }
        },

        // Devices
        Component {
            StackPage {
                Component {
                    NetworkPage {}
                }
                Component {
                    EthernetDetailPage {}
                }
                Component {
                    AddNetworkPage {}
                }
                Component {
                    NetworkDetailPage {}
                }
                Component {
                    AddVpnPage {}
                }
                Component {
                    AllNetworksPage {}
                }
                Component {
                    SavedNetworksPage {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    BluetoothPage {}
                }
                Component {
                    BtDeviceInfo {}
                }
                Component {
                    BluetoothPairing {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    AudioPage {}
                }
                Component {
                    AppVolumes {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    DisplaysPage {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    IdleLockPage {}
                }
                Component {
                    BatteryPage {}
                }
            }
        },

        // System
        Component {
            StackPage {
                Component {
                    AppsPage {}
                }
                Component {
                    AllApps {}
                }
                Component {
                    AppInfo {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    KeyboardPage {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    LanguageAndRegion {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    PluginsPage {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    BackupPage {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    UpdatesPage {}
                }
            }
        },
        Component {
            StackPage {
                Component {
                    AboutPage {}
                }
                Component {
                    AdvancedPage {}
                }
            }
        }
    ]

    readonly property Component placeholderComp: Component {
        PlaceholderComp {}
    }

    component PlaceholderComp: Item {
        property NexusState nState // To avoid the warning from non-existent property

        ColumnLayout {
            anchors.centerIn: parent
            spacing: Tokens.padding.extraSmall

            MaterialIcon {
                Layout.alignment: Qt.AlignHCenter
                text: "handyman"
                color: Colours.palette.m3onSurfaceVariant
                fontStyle: Tokens.font.icon.extraLarge
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("Page under construction")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.title.large
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("This page will be available in a future update.")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.large
            }
        }
    }
}
