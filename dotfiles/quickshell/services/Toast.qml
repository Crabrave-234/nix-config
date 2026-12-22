pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import servicecore 1.0

Singleton {
    id: root

    property bool toastActive: false
    property bool toastVisible: false
    property bool isHovered: false
    property string toastKind: "bluetooth"
    property string eventState: "connected"
    property string title: ""
    property string badgeLabel: ""
    property int batteryLevel: -1
    property string iconName: ""
    property var currentNotif: null

    readonly property color accentColor: {
        if (toastKind === "caffeine") {
            return (eventState === "enabled") ? Theme.blue : Theme.overlay1;
        }
        if (toastKind === "power") {
            if (eventState === "charging" || eventState === "connected") return Theme.green;
            if (eventState === "critical") return Theme.red;
            if (eventState === "warning") return Theme.yellow;
        }
        if (toastKind === "bluetooth" && eventState === "disconnected") {
            return Theme.red;
        }
        return Theme.blue;
    }

    readonly property string iconGlyph: {
        if (toastKind === "caffeine") return (eventState === "enabled") ? "coffee" : "local_cafe";
        if (toastKind === "wallpaper") return "wallpaper";
        if (toastKind === "theme") return "palette";
        if (toastKind === "media") return "music_note";
        if (toastKind === "power") {
            if (eventState === "charging" || eventState === "connected") return "battery_android_frame_bolt";
            if (eventState === "critical") return "battery_alert";
            if (eventState === "warning") return "battery_0_bar";
            return StatusIcons.batterySymbol(false, false, batteryLevel);
        }
        if (toastKind === "audio") return "media_output";
        if (eventState === "disconnected") return "bluetooth_disabled";
        var ic = (iconName || "").toLowerCase();
        if (ic.indexOf("head") !== -1 || ic.indexOf("audio") !== -1 || ic.indexOf("buds") !== -1) return "headphones";
        if (ic.indexOf("mouse") !== -1) return "mouse";
        if (ic.indexOf("keyboard") !== -1) return "keyboard";
        if (ic.indexOf("phone") !== -1) return "smartphone";
        return "bluetooth_connected";
    }

    readonly property string resolvedBadgeLabel: {
        if (badgeLabel.length > 0) return badgeLabel;
        if (toastKind === "caffeine") return (eventState === "enabled") ? "Caffeine Enabled" : "Caffeine Disabled";
        if (toastKind === "wallpaper") return "Current Wallpaper";
        if (toastKind === "theme") return "Theme Applied";
        if (toastKind === "audio") return "Current Audio Output";
        if (toastKind === "power") {
            if (eventState === "charging" || eventState === "connected") return "Charging";
            if (eventState === "critical") return "Critical";
            if (eventState === "warning") return "Low Battery";
            return "On Battery";
        }
        return eventState === "connected" ? "Connected" : "Disconnected";
    }

    function showSystemToast(kind, event, toastTitle, badge, battery, icon) {
        retractTimer.stop();
        toastVisible = true;
        toastKind = kind || "bluetooth";
        eventState = event || "connected";
        title = toastTitle || "";
        badgeLabel = badge || "";
        batteryLevel = (battery !== undefined && battery !== null) ? Number(battery) : -1;
        iconName = icon || "";
        toastActive = true;
        toastTimer.interval = 3800;
        toastTimer.restart();
    }

    function showIpcToast(event, name, battery, icon) {
        var ic = (icon || "").toLowerCase();
        var nm = (name || "").toLowerCase();
        var kind = "bluetooth";
        var state = event || "connected";

        if (ic.indexOf("coffee") !== -1 || ic.indexOf("caffeine") !== -1 || nm.indexOf("caffeine") !== -1) {
            kind = "caffeine";
        } else if (ic.indexOf("wallpaper") !== -1 || ic.indexOf("image") !== -1) {
            kind = "wallpaper";
        } else if (ic.indexOf("theme") !== -1 || ic.indexOf("matugen") !== -1) {
            kind = "theme";
        } else if (ic.indexOf("battery") !== -1 || ic.indexOf("charg") !== -1 || ic.indexOf("power") !== -1 || ic.indexOf("caution") !== -1) {
            kind = "power";
            if (ic.indexOf("charg") !== -1) state = "charging";
            else if (ic.indexOf("caution") !== -1 || nm.indexOf("critical") !== -1) state = "critical";
            else if (ic.indexOf("low") !== -1 || nm.indexOf("low") !== -1) state = "warning";
        } else if (ic.indexOf("audio-card") !== -1 || ic.indexOf("audio-headphones") !== -1 || ic.indexOf("audio-speakers") !== -1 || ic.indexOf("video-display") !== -1) {
            kind = "audio";
        }

        showSystemToast(kind, state, name || "System Event", "", battery, icon || "audio-headset");
    }

    function invokeDefaultNotifAction() {
        var raw = currentNotif?.rawNotif;
        if (!ShellState.locked && raw && raw.actions) {
            var act = raw.actions.find(a => {
                if (!a) return false;
                var aId = (a.id || "").toLowerCase();
                var aTxt = (a.text || "").toLowerCase();
                return aId === "default" || aId === "activate" || aTxt === "activate";
            });
            if (act) act.invoke();
        }
        dismissCurrent(true);
    }

    function dismissCurrent(userDismissed) {
        if (!toastActive) return;

        if (toastKind === "notification" && currentNotif) {
            var dismissedUid = currentNotif.uid;
            currentNotif = null;
            Notifications.dismissPopup(dismissedUid, Boolean(userDismissed));
            return;
        }

        var popups = Notifications.activePopups;
        if (popups.length > 0) {
            _activateNotification(popups[0]);
            return;
        }
        _beginRetract();
    }

    function _activateNotification(notif) {
        retractTimer.stop();
        currentNotif = notif;
        toastKind = "notification";
        toastVisible = true;
        toastActive = true;
        toastTimer.interval = 5000;
        toastTimer.restart();
    }

    function _beginRetract() {
        toastActive = false;
        currentNotif = null;
        retractTimer.restart();
    }

    function syncWithPopupQueue() {
        var popups = Notifications.activePopups;

        if (!toastActive || toastKind !== "notification") {
            if (popups.length > 0) {
                _activateNotification(popups[0]);
            } else if (!toastActive) {
                currentNotif = null;
            }
            return;
        }

        if (popups.length === 0) {
            _beginRetract();
            return;
        }

        var latest = popups[0];
        if (!currentNotif || !popups.some(p => p.uid === currentNotif.uid)) {
            _activateNotification(latest);
        } else if (latest.urgency === NotificationUrgency.Critical && currentNotif.uid !== latest.uid) {
            _activateNotification(latest);
        }
    }

    Timer {
        id: toastTimer
        interval: 5000
        repeat: false
        onTriggered: {
            if (!root.isHovered) {
                root.dismissCurrent(false);
            } else {
                toastTimer.interval = 2000;
                toastTimer.restart();
            }
        }
    }

    Timer {
        id: retractTimer
        interval: 280
        repeat: false
        onTriggered: {
            if (Notifications.activePopups.length > 0) {
                root.syncWithPopupQueue();
            } else if (!root.toastActive) {
                root.toastVisible = false;
            }
        }
    }
}
