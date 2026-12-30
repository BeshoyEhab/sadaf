pragma Singleton

import QtQuick
import Quickshell
import Caelestia.Config

// Room for larger text. Sizes never shrink, and stay exact at the normal size.
Singleton {
    readonly property real scale: Math.max(1, GlobalConfig.appearance.font.scale)

    // The height of something that holds lines of text
    function tall(size: real): real {
        return Math.round(size * scale);
    }

    // The width of a panel or card: less, because the screen does not grow
    function wide(size: real): real {
        return Math.round(size * (1 + (scale - 1) * 0.6));
    }
}
