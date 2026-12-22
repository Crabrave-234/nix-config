//@ pragma DropExpensiveFonts
//@ pragma NativeTextRendering
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.services
import servicecore 1.0
import qs.modules.overlays
import qs.modules.launcher
import qs.modules.lockscreen

ShellRoot {
    id: root

    Component.onCompleted: {
        Theme;
        Hypr;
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

    GlobalShortcut {
        name: "launcher"
        description: "Toggle application launcher"
        onPressed: ShellState.toggleLauncher()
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
            if (ShellState.locked) {
                lockUnloadTimer.stop();
                if (!lockLoader.active)
                    lockLoader.active = true;
            } else if (lockLoader.active) {
                lockUnloadTimer.restart();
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

    Timer {
        id: lockUnloadTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (!ShellState.locked && (!lockLoader.item || !lockLoader.item.hasActiveLock)) {
                lockLoader.active = false;
                if (typeof gc === "function")
                    gc();
            }
        }
    }

    LazyLoader {
        id: lockLoader
        LockController {}
    }

    ScreenOverlays {}
}
