pragma Singleton

import QtQuick
import Quickshell
import servicecore 1.0

Singleton {
  id: root

  readonly property int windowStateTick: NiriIpcBackend.stateTick
  readonly property var workspaces: NiriIpcBackend.workspaces
  readonly property var focusedWorkspace: {
    var ws = NiriIpcBackend.focusedWorkspace;
    return (ws && ws.id !== undefined) ? ws : null;
  }
  readonly property string focusedOutputName: NiriIpcBackend.focusedOutputName
  readonly property var activeToplevel: {
    var win = NiriIpcBackend.activeToplevel;
    return (win && win.id !== undefined) ? win : null;
  }
  readonly property bool overviewOpen: NiriIpcBackend.overviewOpen

  readonly property ShellScreen activeScreen: {
    var screens = Quickshell.screens ?? [];
    if (root.focusedOutputName) {
      for (var i = 0; i < screens.length; i++) {
        if (screens[i] && screens[i].name === root.focusedOutputName) {
          return screens[i];
        }
      }
    }
    return screens.length > 0 ? screens[0] : null;
  }

  function focusWorkspace(ws) {
    var target = (typeof ws === "object" && ws !== null) ? (ws.idx ?? ws.id) : ws;
    if (!target) return;
    NiriIpcBackend.focusWorkspace(target);
  }

  function exit() {
    NiriIpcBackend.quit();
  }

  Component.onCompleted: NiriIpcBackend.startEventStream()
}
