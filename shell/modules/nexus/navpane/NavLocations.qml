pragma ComponentBehavior: Bound

import "SettingsSearch.js" as SettingsSearch
import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.services
import qs.modules.nexus
import qs.modules.nexus.common

VerticalFadeFlickable {
    id: root

    required property NexusState nState

    // Search filter (int model + index lookup: Repeater with a JS-array
    // model does not render delegates in this build; and every read of a
    // list<var> rewraps its elements, so reference identity never survives
    // across reads — carry the registry index explicitly instead of indexOf).
    readonly property var filteredPages: {
        const q = root.nState.searchText.trim().toLowerCase();
        const all = PageRegistry.pages;
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const p = all[i];
            if (!q || `${p.label ?? ""} ${p.description ?? ""} ${p.keywords ?? ""}`.toLowerCase().includes(q))
                out.push({
                    page: p,
                    idx: i
                });
        }
        return out;
    }

    readonly property bool showingResults: root.nState.searchText.trim().length > 0

    // Int-model + index lookup, as for filteredPages
    readonly property var searchResults: {
        if (!showingResults)
            return [];
        const live = SearchIndex.entries.filter(e => e.item).map(e => ({
                    page: e.page,
                    subs: e.subs,
                    label: String(e.labelFn() ?? ""),
                    sub: String(e.subFn() ?? "")
                }));
        return SettingsSearch.find(root.nState.searchText, PageRegistry.pages, searchRows.rows, live, 30);
    }

    function openResult(r: var): void {
        // Keep the search text, so more results can be tried
        if (!r)
            return;
        root.nState.gotoRow(r);
    }

    Connections {
        function onSearchAccepted(): void {
            root.openResult(root.searchResults[0]);
        }

        target: root.nState
    }

    // Settings can open on a page that is further down in this list
    function showCurrent(): void {
        const row = showingResults ? null : list.itemAt(nState.currentPageIdx);
        if (!row || height <= 0)
            return;
        const room = row.height * 2; // The edges of the list fade out
        const top = row.y - room, bottom = row.y + row.height + room;
        const lowest = contentHeight + bottomMargin - height;
        if (top < contentY)
            contentY = Math.max(-topMargin, top);
        else if (bottom > contentY + height && lowest > -topMargin)
            contentY = Math.min(lowest, bottom - height);
    }

    onHeightChanged: Qt.callLater(showCurrent)
    onContentHeightChanged: Qt.callLater(showCurrent)

    Connections {
        function onCurrentPageIdxChanged(): void {
            Qt.callLater(root.showCurrent);
        }

        target: root.nState
    }

    SearchRows {
        id: searchRows
    }

    topMargin: Tokens.padding.large
    bottomMargin: Tokens.padding.large
    contentHeight: content.implicitHeight

    ColumnLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spacing.extraSmall

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.padding.large
            visible: root.showingResults && root.searchResults.length === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: qsTr("No settings found for “%1”").arg(root.nState.searchText.trim())
            color: Colours.palette.m3onSurfaceVariant
        }

        Repeater {
            id: list

            model: root.showingResults ? root.searchResults.length : root.filteredPages.length

            ColumnLayout {
                id: entry

                required property int index

                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall

                StyledText {
                    Layout.fillWidth: true
                    Layout.topMargin: entry.index > 0 ? Tokens.spacing.medium : 0
                    Layout.leftMargin: Tokens.padding.large
                    visible: !root.showingResults && item.isCategoryStart
                    text: PageRegistry.categories[item.modelData?.category] ?? ""
                    color: Colours.palette.m3primary
                    font: Tokens.font.label.medium
                    elide: Text.ElideRight
                }

                StyledRect {
                    id: item

                    readonly property int index: entry.index

                    // Results branch (search non-empty): materialized row match.
                    // Pages branch (empty query): identical reads to before.
                    readonly property var result: root.showingResults ? root.searchResults[index] : null
                    readonly property string resultPageLabel: result == null ? "" : (PageRegistry.pages[result.page]?.label ?? "")
                    readonly property string resultIcon: result == null ? "" : (PageRegistry.pages[result.page]?.icon ?? "")
                    readonly property string resultSub: result == null ? "" : (result.isPage ? result.sub : [resultPageLabel, result.title].filter(s => s).join(" › "))

                    readonly property var modelData: root.filteredPages[index]?.page
                    // Filtered position differs from registry position: the entry
                    // carries the real index (indexOf is unusable — list<var>
                    // reads rewrap elements, so identity never matches).
                    // During filter transitions a delegate can outlive its row
                    // (entry undefined, pageIdx -1): every access below tolerates
                    // that.
                    readonly property int pageIdx: root.filteredPages[index]?.idx ?? -1

                    readonly property bool isCurrentPage: root.showingResults ? false : pageIdx === root.nState.currentPageIdx
                    // Results are one flat group (first/last rounding); pages
                    // branch keeps the per-category grouping exactly as before.
                    readonly property bool isCategoryStart: root.showingResults ? index === 0 : (index === 0 || root.filteredPages[index - 1]?.page.category !== modelData?.category)
                    readonly property bool isCategoryEnd: root.showingResults ? index === root.searchResults.length - 1 : (index === root.filteredPages.length - 1 || root.filteredPages[index + 1]?.page.category !== modelData?.category)

                    Layout.fillWidth: true
                    implicitHeight: {
                        const h = layout.implicitHeight + layout.anchors.margins * 2;
                        return h % 2 === 0 ? h : h + 1;
                    }

                    color: isCurrentPage ? Colours.palette.m3secondaryContainer : root.showingResults ? Colours.layer(Colours.palette.m3surfaceContainerHigh, 2) : "transparent"

                    topLeftRadius: stateLayer.pressed ? Tokens.rounding.medium : !root.showingResults ? Tokens.rounding.extraLarge : isCategoryStart ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall
                    topRightRadius: stateLayer.pressed ? Tokens.rounding.medium : !root.showingResults ? Tokens.rounding.extraLarge : isCategoryStart ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall
                    bottomLeftRadius: stateLayer.pressed ? Tokens.rounding.medium : !root.showingResults ? Tokens.rounding.extraLarge : isCategoryEnd ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall
                    bottomRightRadius: stateLayer.pressed ? Tokens.rounding.medium : !root.showingResults ? Tokens.rounding.extraLarge : isCategoryEnd ? Tokens.rounding.extraLarge : Tokens.rounding.extraSmall

                    RadiusBehavior on topLeftRadius {}
                    RadiusBehavior on topRightRadius {}
                    RadiusBehavior on bottomLeftRadius {}
                    RadiusBehavior on bottomRightRadius {}

                    StateLayer {
                        id: stateLayer

                        accessibleName: (root.showingResults ? item.result?.label : item.modelData?.label) ?? ""
                        Accessible.description: root.showingResults ? item.resultSub : (item.modelData?.description ?? "")
                        Accessible.selected: item.isCurrentPage
                        anchors.fill: parent
                        topLeftRadius: parent.topLeftRadius
                        topRightRadius: parent.topRightRadius
                        bottomLeftRadius: parent.bottomLeftRadius
                        bottomRightRadius: parent.bottomRightRadius

                        onClicked: {
                            if (root.showingResults) {
                                root.openResult(item.result);
                            } else if (item.pageIdx >= 0) {
                                // Never write a stale -1 (transient delegate): it would
                                // stick the content on the under-construction fallback.
                                root.nState.currentPageIdx = item.pageIdx;
                            }
                        }
                    }

                    RowLayout {
                        id: layout

                        anchors.fill: parent
                        anchors.margins: root.showingResults ? Tokens.padding.medium : Tokens.padding.small
                        anchors.leftMargin: Tokens.padding.large
                        anchors.rightMargin: Tokens.padding.large
                        spacing: Tokens.spacing.medium

                        MaterialIcon {
                            text: root.showingResults ? item.resultIcon : (item.modelData?.icon ?? "")
                            color: item.isCurrentPage ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                            fontStyle: Tokens.font.icon.medium
                            fill: item.isCurrentPage && !item.modelData?.noFill ? 1 : 0
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            StyledText {
                                Accessible.ignored: true // Said by the button
                                Layout.fillWidth: true
                                text: root.showingResults ? (item.result?.label ?? "") : (item.modelData?.label ?? "")
                                font: Tokens.font.body.medium
                                elide: Text.ElideRight
                            }

                            StyledText {
                                Accessible.ignored: true // Said by the button
                                Layout.fillWidth: true
                                visible: root.showingResults
                                text: item.resultSub
                                color: Colours.palette.m3onSurfaceVariant
                                font: Tokens.font.label.small
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }
    }

    component RadiusBehavior: Behavior {
        Anim {
            type: Anim.DefaultEffects
        }
    }
}
