pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import Caelestia.Internal
import qs.modules.bar as Bar

// Keeps windows clear of the bar on its edge, and of the border on the others.
Scope {
    id: root

    required property ShellScreen screen
    required property Bar.BarWrapper bar

    Zone {
        edge: EdgeZone.Left
    }

    Zone {
        edge: EdgeZone.Right
    }

    Zone {
        edge: EdgeZone.Top
    }

    Zone {
        edge: EdgeZone.Bottom
    }

    component Zone: EdgeZone {
        // Null for a moment when the screen is switched off
        screen: root.screen?.name ?? ""
        size: GlobalConfig.bar.positioningEdge === edge ? root.bar.exclusiveZone : root.bar.borderZone
    }
}
