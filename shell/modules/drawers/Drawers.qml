pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia.Config
import qs.services

Variants {
    model: Screens.screens

    Scope {
        id: scope

        required property ShellScreen modelData

        // Made again when the bar moves to another edge: many panels change sides then,
        // and an item whose anchors are swapped keeps its old, stretched size.
        Variants {
            model: [GlobalConfig.bar.positioningEdge]

            Scope {
                required property int modelData

                Exclusions {
                    screen: scope.modelData
                    bar: content.bar
                }

                ContentWindow {
                    id: content

                    screen: scope.modelData
                }
            }
        }
    }
}
