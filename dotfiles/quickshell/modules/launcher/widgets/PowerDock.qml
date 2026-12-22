import QtQuick
import qs.services
import qs.components

Rectangle {
    id: powerDock

    property string armedAction: ""

    implicitWidth: 36
    implicitHeight: dockCol.implicitHeight + 12
    radius: width / 2
    color: Theme.mantle


    Timer {
        id: armResetTimer
        interval: 3000
        repeat: false
        onTriggered: powerDock.armedAction = ""
    }

    function triggerArmedPower(actionName) {
        if (armedAction === actionName) {
            armResetTimer.stop();
            armedAction = "";
            ShellState.closeLauncher();
            if (actionName === "logout") {
                Hypr.exit();
            } else if (actionName === "reboot") {
                Power.reboot();
            } else if (actionName === "poweroff") {
                Power.poweroff();
            }
        } else {
            armedAction = actionName;
            armResetTimer.restart();
        }
    }

    function triggerSuspend() {
        armedAction = "";
        armResetTimer.stop();
        if (!Power.suspend(true)) {
            Toast.showSystemToast("caffeine", "enabled", "Caffeine Active", "Suspend blocked while awake", -1);
            return;
        }
        ShellState.closeLauncher();
    }

    Column {
        id: dockCol
        anchors.centerIn: parent
        spacing: 4

        Repeater {
            model: [
                { id: "lock", icon: "lock", size: 14, accent: Theme.peach, armed: false },
                { id: "suspend", icon: "bedtime", size: 15, accent: Theme.sapphire, armed: false },
                { id: "logout", icon: "logout", size: 14, accent: Theme.maroon, armed: true },
                { id: "reboot", icon: "restart_alt", size: 15, accent: Theme.yellow, armed: true },
                { id: "poweroff", icon: "power_settings_new", size: 15, accent: Theme.red, armed: true }
            ]

            delegate: IconToggleButton {
                required property var modelData
                buttonSize: 24
                restRadius: 7
                iconText: modelData.icon
                iconSize: modelData.size
                accentColor: modelData.accent
                activeState: modelData.armed && powerDock.armedAction === modelData.id
                onTriggered: {
                    if (modelData.id === "lock") ShellState.lock();
                    else if (modelData.id === "suspend") powerDock.triggerSuspend();
                    else powerDock.triggerArmedPower(modelData.id);
                }
            }
        }
    }
}
