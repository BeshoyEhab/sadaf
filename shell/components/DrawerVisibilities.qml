import Quickshell

PersistentProperties {
    property bool bar
    property bool osd
    property bool session
    property bool launcher
    property bool dashboard
    property bool utilities
    property bool sidebar
    property bool workspaceOverview
    property bool launcherHasText
    property bool launcherShortcutActive

    // Which tab the dashboard shows when it opens next, by its name there
    property string dashboardTab

    function toggleDashboard(tab: string): void {
        if (!dashboard)
            dashboardTab = tab;
        dashboard = !dashboard;
    }
}
