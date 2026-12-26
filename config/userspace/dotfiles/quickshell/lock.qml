//@ pragma DropExpensiveFonts
//@ pragma NativeTextRendering
import QtQuick
import Quickshell
import qs.services
import qs.modules.lockscreen

ShellRoot {
  id: lockEntry

  property bool _started: false

  Component.onCompleted: {
    Theme;
    Power;
    Media;
    ShellState;
    ShellState.lock();
    _started = true;
  }

  Connections {
    target: ShellState
    function onLockedChanged() {
      if (lockEntry._started && !ShellState.locked) {
        Qt.quit();
      }
    }
  }

  LockController {}
}
