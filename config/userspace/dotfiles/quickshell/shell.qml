//@ pragma DropExpensiveFonts
//@ pragma NativeTextRendering
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import servicecore 1.0
import qs.modules.overlays
import qs.modules.launcher

ShellRoot {
  id: root

  Component.onCompleted: {
    Theme;
    Niri;
    Audio;
    OsdState;
    Power;
    Bt;
    Media;
    Notifications;
    Toast;
    Apps;
    ShellState;

    ShellState.openLauncher();
  }

  Binding {
    target: SystemMonitorBackend
    property: "active"
    value: ShellState.launcherOpen
  }

  IpcHandler {
    target: "shell"

    function toggleLauncher(): void {
      ShellState.toggleLauncher();
    }
    function cycleAudioSink(): void {
      Audio.cycleSink();
    }
    function cycleMediaSource(): void {
      Media.cycleSource();
    }
    function mediaPlayPause(): void {
      Media.playPause();
    }
    function mediaNext(): void {
      Media.next();
    }
    function mediaPrevious(): void {
      Media.previous();
    }
    function toggleDnd(): void {
      Notifications.toggleDnd();
    }
    function toggleCaffeine(): void {
      Power.toggleCaffeine();
    }
    function clearNotifications(): void {
      Notifications.clearAllHistory();
    }
    function lock(): void {
      ShellState.lock();
    }
    function unlock(): void {
      ShellState.unlock();
    }
    function applyWallpaper(path: string): void {
      Theme.applyWallpaper(path);
    }
    function nextWallpaper(): void {
      Theme.nextWallpaper();
    }
    function triggerBluetoothToast(event: string, name: string, battery: int): void {
      Toast.showSystemToast("bluetooth", event, name, "", battery, "audio-headset");
    }
    function showPowerToast(event: string, name: string, battery: int, icon: string): void {
      Toast.showIpcToast(event, name, battery, icon);
    }
    function showToast(event: string, name: string, battery: int, icon: string): void {
      Toast.showIpcToast(event, name, battery, icon);
    }
  }

  Connections {
    target: ShellState
    function onLauncherOpenChanged() {
      if (ShellState.launcherOpen) {
        launcherUnloadTimer.stop();
        if (!launcher.active)
          launcher.active = true;
      } else if (launcher.active) {
        launcherUnloadTimer.restart();
      }
    }
    function onLockedChanged() {
      if (ShellState.locked && !lockProc.running) {
        lockProc.running = true;
      }
    }
  }

  Timer {
    id: launcherUnloadTimer
    interval: 450
    repeat: false
    onTriggered: {
      if (!ShellState.launcherOpen) {
        launcher.active = false;
        if (typeof gc === "function")
          gc();
      }
    }
  }

  LazyLoader {
    id: launcher
    LauncherWindow {}
  }

  Process {
    id: lockProc
    command: [
      "env",
      "QSG_RHI_BACKEND=vulkan",
      "QSG_RENDER_LOOP=basic",
      "QML_IMPORT_PATH=/home/kaushik/.config/quickshell:/run/current-system/sw/lib/qt-6/qml",
      "quickshell", "-n", "-p", "/home/kaushik/.config/quickshell/lock.qml"
    ]
    onExited: {
      if (ShellState.locked) ShellState.unlock();
    }
  }

  ScreenOverlays {}
}
