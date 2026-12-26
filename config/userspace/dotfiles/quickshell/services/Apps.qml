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

  function rebuild() {
    root._hasIndexed = true;
    var raw = DesktopEntries.applications?.values ?? [];
    var indexed = AppSearch.indexApplications(raw, Quickshell.iconPath, Theme.homeDir);
    if (indexed.length > 0 || root.indexedApps.length > 0) {
      root.indexedApps = indexed;
    }
    var nextDefault = indexed.length > 0
      ? AppSearch.buildDefaultApps(indexed, "APPLICATIONS")
      : [];
    if (nextDefault.length > 0 || root.defaultApps.length > 0) {
      root.defaultApps = nextDefault;
    }
  }

  Timer {
    id: rebuildTimer
    interval: 40
    repeat: false
    onTriggered: root.rebuild()
  }

  Component.onCompleted: {
    rebuildTimer.restart();
  }

  Connections {
    target: DesktopEntries
    function onApplicationsChanged() {
      rebuildTimer.restart();
    }
  }

  Connections {
    target: DesktopEntries.applications ?? null
    function onValuesChanged() {
      rebuildTimer.restart();
    }
  }
}
