import QtQuick
import Quickshell
import qs.services

// One Variants per screen, one Variants per window surface on that screen.
//
// Variants, not ScriptModel + Repeater: a window is not an Item, so a Repeater
// cannot parent it, and ScriptModel is a plain list model with no delegate of
// its own. Variants instantiates its child once per model entry regardless of
// type, which is what a window needs (the background does the same).
//
// By id: each layout change gives new surface objects, and by those a window would be closed
// and opened again whenever something is moved.
Variants {
    id: root

    model: Screens.screens

    delegate: Scope {
        id: screenScope

        required property ShellScreen modelData
        // Null for a moment when the screen is switched off
        readonly property string screenName: modelData?.name ?? ""

        Variants {
            model: SurfaceLayout.windowsFor(screenScope.screenName).map(s => s.id)

            WindowSurface {
                required property string modelData

                surface: SurfaceLayout.surfaceOf(modelData)
                screen: screenScope.modelData
            }
        }

        Variants {
            model: SurfaceLayout.panelsFor(screenScope.screenName).map(s => s.id)

            PanelSurface {
                required property string modelData

                surface: SurfaceLayout.surfaceOf(modelData)
                screen: screenScope.modelData
            }
        }
    }
}
