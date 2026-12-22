import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import servicecore 1.0

Item {
    id: statusRoot

    property string armedAction: ""
    property string inlineAlert: ""
    signal interactionCompleted()

    implicitHeight: topBarRow.implicitHeight
    height: topBarRow.implicitHeight

    component GlassPill: Rectangle {
        id: glassPill
        property bool interactive: true
        property bool activeHighlight: false
        property int acceptedButtons: Qt.LeftButton
        default property alias content: innerRow.data

        signal pillClicked(var mouse)
        signal pillWheeled(var wheel)

        implicitWidth: innerRow.implicitWidth + 20
        implicitHeight: 30
        radius: 8
        color: {
            if (activeHighlight) return Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.28);
            if (interactive && pillMouse.containsMouse) return Qt.rgba(Theme.surface2.r, Theme.surface2.g, Theme.surface2.b, 0.88);
            return Qt.rgba(Theme.surface1.r, Theme.surface1.g, Theme.surface1.b, 0.72);
        }

        Behavior on color { ColorAnimation { duration: 150 } }

        RowLayout {
            id: innerRow
            anchors.centerIn: parent
            spacing: 7
        }

        MouseArea {
            id: pillMouse
            anchors.fill: parent
            visible: glassPill.interactive
            hoverEnabled: true
            acceptedButtons: glassPill.acceptedButtons
            cursorShape: glassPill.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: mouse => glassPill.pillClicked(mouse)
            onWheel: wheel => glassPill.pillWheeled(wheel)
        }
    }

    function triggerArmedPower(actionName) {
        inlineAlert = "";
        if (armedAction === actionName) {
            armResetTimer.stop();
            armedAction = "";
            if (actionName === "reboot") {
                Power.reboot();
            } else if (actionName === "poweroff") {
                Power.poweroff();
            }
        } else {
            armedAction = actionName;
            armResetTimer.restart();
        }
        interactionCompleted();
    }

    function triggerSuspend() {
        armedAction = "";
        armResetTimer.stop();
        if (!Power.suspend(false)) {
            inlineAlert = "Caffeine active — suspend blocked";
            alertTimer.restart();
        } else {
            inlineAlert = "";
        }
        interactionCompleted();
    }

    Timer {
        id: armResetTimer
        interval: 3000
        repeat: false
        onTriggered: statusRoot.armedAction = ""
    }

    Timer {
        id: alertTimer
        interval: 2800
        repeat: false
        onTriggered: statusRoot.inlineAlert = ""
    }

    RowLayout {
        id: topBarRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 12

        // Top Left Contents
        Rectangle {
            id: leftDock
            implicitWidth: leftChipsRow.implicitWidth + 12
            implicitHeight: 42
            radius: 13
            color: Qt.rgba(Theme.mantle.r, Theme.mantle.g, Theme.mantle.b, 0.62)
            Layout.alignment: Qt.AlignVCenter

            RowLayout {
                id: leftChipsRow
                anchors.centerIn: parent
                spacing: 6

                GlassPill {
                    onPillClicked: {
                        NetworkBackend.refresh();
                        statusRoot.interactionCompleted();
                    }

                    MaterialIcon {
                        text: StatusIcons.networkSymbol(NetworkBackend.netType, NetworkBackend.netPowered, NetworkBackend.netLabel)
                        iconSize: 15
                        color: NetworkBackend.netPowered
                            ? (NetworkBackend.netLabel !== "Disconnected" ? Theme.blue : Theme.subtext0)
                            : Theme.overlay1
                    }

                    Text {
                        text: NetworkBackend.netLabel
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Theme.subtext0
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        Layout.maximumWidth: 160
                    }
                }

                GlassPill {
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPillClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            Audio.cycleSink();
                        } else {
                            Audio.toggleMute();
                        }
                        statusRoot.interactionCompleted();
                    }
                    onPillWheeled: wheel => {
                        Audio.adjustVolume(wheel.angleDelta.y > 0 ? 0.03 : -0.03);
                        statusRoot.interactionCompleted();
                    }

                    MaterialIcon {
                        text: StatusIcons.volumeSymbol(Audio.muted, Audio.volume)
                        iconSize: 15
                        color: Audio.muted ? Theme.red : Theme.sapphire
                    }

                    Text {
                        text: Audio.muted ? "Muted" : (Math.round(Audio.volume * 100) + "%")
                        font.family: Theme.fontNumber
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: Theme.subtext0
                    }
                }

                GlassPill {
                    id: battChip
                    interactive: false

                    readonly property color battColor: {
                        if (Power.isCharging || Power.isPluggedIn) return Theme.green;
                        if (Power.batteryPct <= 20) return Theme.red;
                        if (Power.batteryPct <= 35) return Theme.yellow;
                        return Theme.teal;
                    }

                    MaterialIcon {
                        text: StatusIcons.batterySymbol(Power.isPluggedIn, Power.isCharging, Power.batteryPct)
                        iconSize: 16
                        color: battChip.battColor
                    }

                    Text {
                        text: Power.batteryPct + "%"
                        font.family: Theme.fontNumber
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: Theme.subtext0
                    }
                }

                GlassPill {
                    activeHighlight: Notifications.dndActive
                    onPillClicked: {
                        Notifications.toggleDnd();
                        statusRoot.interactionCompleted();
                    }

                    MaterialIcon {
                        text: Notifications.dndActive ? "notifications_off" : "notifications"
                        iconSize: 15
                        fillValue: Notifications.dndActive ? 1 : 0
                        color: Notifications.dndActive
                            ? Theme.red
                            : (Notifications.historyCount > 0 ? Theme.peach : Theme.subtext1)
                    }

                    Text {
                        text: {
                            if (Notifications.dndActive) return "DND";
                            var c = Notifications.historyCount;
                            if (c === 0) return "No Alerts";
                            return c === 1 ? "1 Alert" : (c + " Alerts");
                        }
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Theme.subtext0
                    }

                    Rectangle {
                        visible: Notifications.historyCount > 0 && !Notifications.dndActive
                        Layout.preferredWidth: 6
                        Layout.preferredHeight: 6
                        radius: 3
                        color: Theme.peach
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        // Top Right Contents
        RowLayout {
            spacing: 10
            Layout.alignment: Qt.AlignVCenter

            Rectangle {
                visible: statusRoot.armedAction.length > 0 || statusRoot.inlineAlert.length > 0
                implicitWidth: promptLabel.implicitWidth + 24
                implicitHeight: 42
                radius: 13
                color: statusRoot.armedAction === "poweroff"
                    ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.28)
                    : Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.28)

                Text {
                    id: promptLabel
                    anchors.centerIn: parent
                    text: {
                        if (statusRoot.inlineAlert.length > 0) return statusRoot.inlineAlert;
                        if (statusRoot.armedAction === "reboot") return "Click reboot again to confirm";
                        if (statusRoot.armedAction === "poweroff") return "Click power off again to confirm";
                        return "";
                    }
                    font.family: Theme.fontDisplay
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: Theme.subtext0
                }
            }

            Rectangle {
                implicitWidth: powerDockRow.implicitWidth + 12
                implicitHeight: 42
                radius: 13
                color: Qt.rgba(Theme.mantle.r, Theme.mantle.g, Theme.mantle.b, 0.62)

                RowLayout {
                    id: powerDockRow
                    anchors.centerIn: parent
                    spacing: 6

                    IconToggleButton {
                        buttonSize: 30
                        iconSize: 16
                        iconText: "bedtime"
                        accentColor: Theme.sapphire
                        restColor: Qt.rgba(Theme.surface1.r, Theme.surface1.g, Theme.surface1.b, 0.72)
                        onTriggered: statusRoot.triggerSuspend()
                    }

                    IconToggleButton {
                        buttonSize: 30
                        iconSize: 16
                        iconText: "restart_alt"
                        accentColor: Theme.yellow
                        restColor: Qt.rgba(Theme.surface1.r, Theme.surface1.g, Theme.surface1.b, 0.72)
                        activeState: statusRoot.armedAction === "reboot"
                        onTriggered: statusRoot.triggerArmedPower("reboot")
                    }

                    IconToggleButton {
                        buttonSize: 30
                        iconSize: 16
                        iconText: "power_settings_new"
                        accentColor: Theme.red
                        restColor: Qt.rgba(Theme.surface1.r, Theme.surface1.g, Theme.surface1.b, 0.72)
                        activeState: statusRoot.armedAction === "poweroff"
                        onTriggered: statusRoot.triggerArmedPower("poweroff")
                    }
                }
            }
        }
    }
}
