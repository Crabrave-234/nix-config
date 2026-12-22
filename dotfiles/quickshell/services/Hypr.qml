pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root

    property int windowStateTick: 0

    Connections {
        target: Hyprland
        enabled: ShellState.launcherOpen
        function onRawEvent(event) {
            if (!event || !event.name) return;
            var n = event.name;
            if (n === "activewindow" || n === "activewindowv2" ||
                n === "workspace" || n === "workspacev2" ||
                n === "openwindow" || n === "closewindow" ||
                n === "movewindow" || n === "movewindowv2" ||
                n === "windowtitle" || n === "windowtitlev2") {
                root.windowStateTick += 1;
            }
        }
    }

    readonly property HyprlandMonitor focusedMonitor: Hyprland.focusedMonitor
    readonly property HyprlandWorkspace focusedWorkspace: Hyprland.focusedWorkspace

    readonly property ShellScreen activeScreen: {
        var focusedName = focusedMonitor?.name ?? "";
        var screens = Quickshell.screens ?? [];
        if (focusedName) {
            for (var i = 0; i < screens.length; i++) {
                var scr = screens[i];
                var mon = scr ? Hyprland.monitorFor(scr) : null;
                if (mon && mon.name === focusedName) return scr;
            }
        }
        return screens.length > 0 ? screens[0] : null;
    }

    function monitorFor(screen) {
        return screen ? Hyprland.monitorFor(screen) : null;
    }

    function hasFullscreenFor(screen) {
        var mon = monitorFor(screen);
        var ws = mon?.activeWorkspace ?? focusedWorkspace;
        return Boolean(ws?.hasFullscreen);
    }

    function focusWorkspace(ws) {
        if (!ws) return;
        if (typeof ws.activate === "function") {
            ws.activate();
            return;
        }
        var target = (typeof ws === "number") ? ws : JSON.stringify(String(ws));
        Hyprland.dispatch("hl.dsp.focus({ workspace = " + target + " })");
    }

    function exit() {
        Hyprland.dispatch("hl.dsp.exit()");
    }
}
