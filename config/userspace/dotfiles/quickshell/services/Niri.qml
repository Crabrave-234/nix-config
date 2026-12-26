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
  readonly property var focusedWindowLayout: {
    var l = NiriIpcBackend.focusedWindowLayout;
    return (l && Object.keys(l).length > 0) ? l : null;
  }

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

  function hasFullscreenFor(screen) {
    if (!screen || !root.activeToplevel || !root.focusedWindowLayout) return false;
    if (root.focusedOutputName && screen.name !== root.focusedOutputName) return false;
    var winSize = root.focusedWindowLayout.window_size;
    if (!Array.isArray(winSize) || winSize.length < 2) return false;
    return winSize[0] >= screen.width && winSize[1] >= screen.height;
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
