pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.launcher.items
import qs.modules.launcher.services

StyledListView {
    id: root

    required property StyledTextField search
    required property DrawerVisibilities visibilities

    // The text the results are for. It follows the search box after a very short
    // pause, so keys pressed together cause one search.
    property string debouncedText: ""
    property string selectedFor: ""
    readonly property real highlightRadius: Tokens.rounding.large

    // Snapshot of the unfiltered list, taken when the launcher opens. AppDb
    // keeps inserting and re-sorting as desktop entries arrive and config
    // favourites load; re-applying that to an open list shuffles the visible
    // rows while the user is looking at it. Typed queries stay live; the
    // default list is rebuilt on the next open.
    property var openResults: []

    // Ids of the preview rows currently shown, or empty when the open started
    // after the app DB had settled.
    property var openPreviewIds: []

    // The app search is the slow part. On its own here, it runs once per text and
    // not again when files arrive or a window changes its title.
    readonly property var found: {
        const text = root.debouncedText;
        const search = text && !text.startsWith(GlobalConfig.launcher.actionPrefix);
        return { text: text, apps: search ? Apps.search(text) : [] };
    }

    function valuesFor(state: string): var {
        if (state === "actions")
            return Actions.query(root.debouncedText);
        if (state === "scheme")
            return Schemes.query(root.debouncedText);
        if (state === "variant")
            return M3Variants.query(root.debouncedText);
        if (state === "calc")
            return [0];
        return root.found.text ? Extras.mix(root.found.apps, root.found.text) : root.openResults;
    }

    readonly property string math: {
        const text = root.search.text.trim();
        const prefix = `${GlobalConfig.launcher.actionPrefix}calc `;
        // Without the prefix it was recognised as math by itself
        return text.startsWith(prefix) ? text.slice(prefix.length) : text;
    }

    // Enter can come before the timer: show the results for what is typed now, so
    // that it never opens one for the text before.
    function searchNow(): void {
        if (!debounceTimer.running)
            return;
        debounceTimer.stop();
        root.debouncedText = root.search.text;
    }

    // Not from the rows or the model: when the text changes from apps to a command
    // or a calculation, both keep the previous results until the animation starts.
    function selected(): var {
        return valuesFor(root.state)[root.selectedFor === root.debouncedText ? root.currentIndex : 0];
    }

    function openSelected(): void {
        searchNow();
        if (root.state === "calc") {
            copyResult();
            return;
        }

        const result = selected();
        if (!result)
            return;
        if (root.state === "apps") {
            Extras.open(result);
            root.visibilities.launcher = false;
        } else {
            result.onClicked(root);
        }
    }

    // Worked out again here: the result on screen can still be the previous one.
    function copyResult(): void {
        if (!root.math)
            return;
        Quickshell.execDetached(["wl-copy", Qalculator.eval(root.math, false)]);
        root.visibilities.launcher = false;
    }

    // Before the DB settles only the cached rows exist; show them right away
    // instead of holding the launcher back.
    function loadOpenResults(): void {
        if (!Apps.settled && Apps.previewReady) {
            const rows = Apps.previewResults();
            root.openPreviewIds = rows.map(row => row.id);
            root.openResults = rows;
        } else {
            root.openPreviewIds = [];
            root.openResults = Apps.search("");
        }
    }

    Component.onCompleted: root.loadOpenResults()

    // The DB settled while the launcher is already up: replace the preview rows
    // with the real entries, keeping the preview order, so the rows on screen
    // do not move and the rest is appended below the fold.
    Connections {
        target: Apps

        function onSettledChanged(): void {
            if (!Apps.settled || !root.openPreviewIds.length)
                return;
            root.openResults = Apps.expandPreview(root.openResults, root.openPreviewIds);
            root.openPreviewIds = [];
        }
    }

    Timer {
        id: debounceTimer
        interval: 30
        onTriggered: root.debouncedText = root.search.text
    }

    // Each file search starts a program, so it waits for a longer pause.
    Timer {
        id: filesTimer
        interval: 120
        onTriggered: Extras.findFiles(root.search.text)
    }

    Connections {
        target: root.search
        function onTextChanged() {
            debounceTimer.restart();
            filesTimer.restart();
        }
    }

    model: ScriptModel {
        id: model

        // Files arrive a moment after the rest: keep what is selected then
        onValuesChanged: {
            if (root.selectedFor === root.debouncedText && root.currentIndex > 0)
                return;
            root.selectedFor = root.debouncedText;
            root.currentIndex = 0;
        }
    }

    spacing: Tokens.spacing.small
    orientation: Qt.Vertical
    implicitHeight: (TextSize.tall(Tokens.sizes.launcher.itemHeight) + spacing) * Math.min(Config.launcher.maxShown, count) - spacing

    preferredHighlightBegin: 0
    preferredHighlightEnd: height
    highlightRangeMode: ListView.ApplyRange

    highlightFollowsCurrentItem: false
    highlight: StyledRect {
        // Not Tokens directly: the list creates this while it changes its state,
        // and looking the tokens up then is a binding loop
        radius: root.highlightRadius
        color: Colours.palette.m3onSurface
        opacity: 0.08

        y: root.currentItem?.y ?? 0
        implicitWidth: root.width
        implicitHeight: root.currentItem?.implicitHeight ?? 0

        Behavior on y {
            Anim {}
        }
    }

    state: {
        const text = debouncedText;
        const prefix = GlobalConfig.launcher.actionPrefix;
        if (text.startsWith(prefix)) {
            for (const action of ["calc", "scheme", "variant"])
                if (text.startsWith(`${prefix}${action} `))
                    return action;

            return "actions";
        }

        // Auto-detect math: show calc if input has digits or math functions
        // plus an operator. `!` (factorial) must be included or `4!` stays
        // in apps state and the equation never appears.
        const t = text.trim();
        if (GlobalConfig.launcher.calcAutoDetect
            && t.length > 0 && /[\d]|sqrt|log|sin|cos|tan|pi|abs|ceil|floor/i.test(t)
            && /[+\-*/^%()!]/.test(t))
            return "calc";

        return "apps";
    }

    onStateChanged: {
        if (state === "scheme" || state === "variant")
            Schemes.reload();
    }

    states: [
        State {
            name: "apps"

            PropertyChanges {
                model.values: root.valuesFor("apps")
                root.delegate: appItem
            }
        },
        State {
            name: "actions"

            PropertyChanges {
                model.values: root.valuesFor("actions")
                root.delegate: actionItem
            }
        },
        State {
            name: "calc"

            PropertyChanges {
                model.values: root.valuesFor("calc")
                root.delegate: calcItem
            }
        },
        State {
            name: "scheme"

            PropertyChanges {
                model.values: root.valuesFor("scheme")
                root.delegate: schemeItem
            }
        },
        State {
            name: "variant"

            PropertyChanges {
                model.values: root.valuesFor("variant")
                root.delegate: variantItem
            }
        }
    ]

    transitions: Transition {
        SequentialAnimation {
            ParallelAnimation {
                Anim {
                    target: root
                    property: "opacity"
                    from: 1
                    to: 0
                    duration: Tokens.anim.durations.small
                    easing: Tokens.anim.standardAccel
                }
                Anim {
                    target: root
                    property: "scale"
                    from: 1
                    to: 0.9
                    duration: Tokens.anim.durations.small
                    easing: Tokens.anim.standardAccel
                }
            }
            // NOTE: no PropertyAction on model.values / delegate here. One ran
            // here before and replaced those live bindings with static values,
            // freezing the results after the first state change.
            ParallelAnimation {
                Anim {
                    target: root
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Tokens.anim.durations.small
                    easing: Tokens.anim.standardDecel
                }
                Anim {
                    target: root
                    property: "scale"
                    from: 0.9
                    to: 1
                    duration: Tokens.anim.durations.small
                    easing: Tokens.anim.standardDecel
                }
            }
            // NOTE: no PropertyAction re-enabling add/remove either, for the
            // same reason — it overrode their `enabled: !root.state` bindings.
        }
    }

    StyledScrollBar.vertical: StyledScrollBar {
        flickable: root
    }

    add: Transition {
        enabled: !root.state

        Anim {
            type: Anim.DefaultEffects
            property: "opacity"
            from: 0
            to: 1
        }
    }

    remove: Transition {
        enabled: !root.state

        Anim {
            type: Anim.DefaultEffects
            property: "opacity"
            from: 1
            to: 0
        }
    }

    move: Transition {
        Anim {
            property: "y"
        }
        Anim {
            type: Anim.DefaultEffects
            property: "opacity"
            to: 1
        }
    }

    addDisplaced: Transition {
        Anim {
            property: "y"
            type: Anim.StandardSmall
        }
        Anim {
            type: Anim.DefaultEffects
            property: "opacity"
            to: 1
        }
    }

    displaced: Transition {
        Anim {
            property: "y"
        }
        Anim {
            type: Anim.DefaultEffects
            property: "opacity"
            to: 1
        }
    }

    Component {
        id: appItem

        AppItem {
            visibilities: root.visibilities
        }
    }

    Component {
        id: actionItem

        ActionItem {
            list: root
        }
    }

    Component {
        id: calcItem

        CalcItem {
            list: root
        }
    }

    Component {
        id: schemeItem

        SchemeItem {
            list: root
        }
    }

    Component {
        id: variantItem

        VariantItem {
            list: root
        }
    }
}
