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

  SocketServer {
    active: true
    path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/qs-ipc.sock"

    handler: Socket {
      parser: SplitParser {
        onRead: data => {
          const cmd = data.trim();
          if (cmd === "toggleLauncher") ShellState.toggleLauncher();
          else if (cmd === "nextWallpaper") Theme.nextWallpaper();
          else if (cmd === "cycleAudioSink") Audio.cycleSink();
          else if (cmd === "cycleMediaSource") Media.cycleSource();
          else if (cmd === "mediaNext") Media.next();
          else if (cmd === "mediaPlayPause") Media.playPause();
          else if (cmd === "mediaPrevious") Media.previous();
          else if (cmd === "lock") ShellState.lock();
        }
      }
    }
  }

  LauncherWindow {}

  ScreenOverlays {}
}
