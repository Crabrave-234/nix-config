pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import servicecore 1.0

Singleton {
    id: root

    readonly property bool isPluggedIn: PowerBackend.isPluggedIn
    readonly property bool isCharging: PowerBackend.isCharging
    readonly property int batteryPct: PowerBackend.batteryPct

    property bool caffeineActive: false
    signal wokeFromSleep()

    property bool _initialized: false
    property bool _warned20: false
    property bool _warned10: false
    property real _lastAcEventMs: 0

    Connections {
        target: PowerBackend
        function onWokeFromSleep() {
            root.wokeFromSleep();
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: false
        onTriggered: root._initialized = true
    }

    function _notifyAcEvent(state, title, badge, icon) {
        var now = Date.now();
        if (now - _lastAcEventMs < 500) return;
        _lastAcEventMs = now;
        Toast.showSystemToast("power", state, title, badge, batteryPct, icon);
        if (state === "charging") {
            _warned20 = false;
            _warned10 = false;
        }
    }

    onIsPluggedInChanged: {
        if (!_initialized) return;
        if (isPluggedIn) {
            _notifyAcEvent("charging", "Battery Capacity: " + batteryPct + "%", "Charging", "battery-charging");
        } else {
            _notifyAcEvent("disconnected", "Battery Capacity: " + batteryPct + "%", "On Battery", "battery");
        }
    }

    onIsChargingChanged: {
        if (!_initialized || !isCharging) return;
        _notifyAcEvent("charging", "Battery Capacity: " + batteryPct + "%", "Charging", "battery-charging");
    }

    onBatteryPctChanged: {
        if (!_initialized) return;
        if (isPluggedIn || isCharging) {
            if (batteryPct > 25) _warned20 = false;
            if (batteryPct > 15) _warned10 = false;
            return;
        }

        if (batteryPct <= 10 && !_warned10) {
            _warned10 = true;
            Toast.showSystemToast("power", "critical", "Critical Battery: " + batteryPct + "%!", "Critical", batteryPct, "battery-caution");
            Notifications.pushLocal({
                appName: "Power",
                appIcon: "battery-caution",
                summary: "Battery Critical (" + batteryPct + "%)",
                body: "Battery is dangerously low. Please plug in your charger immediately.",
                urgency: NotificationUrgency.Critical
            });
        } else if (batteryPct <= 20 && !_warned20) {
            _warned20 = true;
            Toast.showSystemToast("power", "warning", "Battery Low: " + batteryPct + "%", "Low Battery", batteryPct, "battery-low");
            Notifications.pushLocal({
                appName: "Power",
                appIcon: "battery-low",
                summary: "Battery Low (" + batteryPct + "%)",
                body: "Laptop battery has reached " + batteryPct + "%. Consider plugging in.",
                urgency: NotificationUrgency.Normal
            });
        }
    }

    Timer {
        id: suspendTimer
        interval: 600
        repeat: false
        onTriggered: PowerBackend.suspend()
    }

    function toggleCaffeine() {
        caffeineActive = !caffeineActive;
        PowerBackend.setSleepInhibited(caffeineActive);
        Toast.showSystemToast(
            "caffeine",
            caffeineActive ? "enabled" : "disabled",
            caffeineActive ? "Sleep inhibited" : "Sleep allowed",
            caffeineActive ? "Caffeine Enabled" : "Caffeine Disabled",
            -1,
            "coffee"
        );
    }

    function suspend(lockFirst) {
        if (caffeineActive) return false;
        if (lockFirst) {
            ShellState.lock();
            suspendTimer.restart();
        } else {
            PowerBackend.suspend();
        }
        return true;
    }

    function reboot() {
        PowerBackend.reboot();
    }

    function poweroff() {
        PowerBackend.poweroff();
    }
}
