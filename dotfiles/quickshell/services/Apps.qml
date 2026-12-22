pragma Singleton

import QtQuick
import Quickshell
import servicecore 1.0

Singleton {
    id: root

    property var indexedApps: []
    property var defaultApps: []
    property bool _hasIndexed: false

    function ensureDefaultApps() {
        if (!root._hasIndexed) {
            root.rebuild();
        }
        if (root.defaultApps.length === 0 && root.indexedApps.length > 0) {
            root.defaultApps = AppSearch.buildDefaultApps(root.indexedApps, "APPLICATIONS");
        }
        return root.defaultApps;
    }

    function releaseDefaultApps() {
        if (root.defaultApps.length > 0) {
            root.defaultApps = [];
        }
    }

    function rebuild() {
        root._hasIndexed = true;
        var raw = DesktopEntries.applications?.values ?? [];
        var indexed = AppSearch.indexApplications(raw, Quickshell.iconPath, Theme.homeDir);
        root.indexedApps = indexed;
        root.defaultApps = ShellState.launcherOpen
            ? AppSearch.buildDefaultApps(indexed, "APPLICATIONS")
            : [];
    }

    Connections {
        target: ShellState
        function onLauncherOpenChanged() {
            if (ShellState.launcherOpen && !root._hasIndexed) {
                root.rebuild();
            }
        }
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            if (root._hasIndexed) root.rebuild();
        }
    }

    Connections {
        target: DesktopEntries.applications ?? null
        function onValuesChanged() {
            if (root._hasIndexed) root.rebuild();
        }
    }
}
