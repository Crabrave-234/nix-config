pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

Singleton {
    id: root

    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter ?? null
    readonly property bool powered: Boolean(adapter && adapter.enabled)

    readonly property BluetoothDevice activeDevice: {
        if (!powered) return null;
        const devs = Bluetooth.devices?.values ?? [];
        return devs.find(d => d && d.connected) ?? null;
    }

    readonly property bool connected: Boolean(activeDevice)
    readonly property string deviceName: !powered ? "Disabled"
        : activeDevice ? (activeDevice.name || activeDevice.deviceName || "Connected")
        : "No Device"
    readonly property int batteryPct: (activeDevice && activeDevice.batteryAvailable)
        ? Math.round(activeDevice.battery * 100) : -1
    readonly property string batteryText: batteryPct >= 0 ? (batteryPct + "%") : ""

    property bool _initialized: false

    Timer {
        interval: 1500
        running: true
        repeat: false
        onTriggered: root._initialized = true
    }

    function togglePower() {
        if (adapter) {
            adapter.enabled = !adapter.enabled;
        } else {
            Quickshell.execDetached(["rfkill", "toggle", "bluetooth"]);
        }
    }

    function openManager() {
        Quickshell.execDetached([Theme.configDir + "/kitty/spawn_kitty.sh", "bluetoothctl"]);
    }

    Instantiator {
        model: Bluetooth.devices
        delegate: QtObject {
            required property BluetoothDevice modelData
            readonly property bool connected: modelData?.connected ?? false

            onConnectedChanged: {
                if (!root._initialized || !modelData) return;
                const devName = modelData.name || modelData.deviceName || "Bluetooth Device";
                const bVal = modelData.batteryAvailable ? Math.round(modelData.battery * 100) : -1;
                Toast.showSystemToast(
                    "bluetooth",
                    connected ? "connected" : "disconnected",
                    devName,
                    connected ? "Connected" : "Disconnected",
                    connected ? bVal : -1,
                    modelData.icon || "audio-headset"
                );
            }
        }
    }
}
