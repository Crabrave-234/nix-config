import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components
import servicecore 1.0

ColumnLayout {
    id: controlsRoot
    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            radius: 10
            color: wifiArea.containsMouse ? Theme.surface1 : Theme.mantle

            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                MaterialIcon {
                    iconSize: 16
                    color: NetworkBackend.netPowered ? (NetworkBackend.netLabel !== "Disconnected" ? Theme.blue : Theme.subtext1) : Theme.overlay1
                    text: StatusIcons.networkSymbol(NetworkBackend.netType, NetworkBackend.netPowered, NetworkBackend.netLabel)
                }

                Text {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    text: NetworkBackend.netLabel
                    textFormat: Text.PlainText
                    font.family: Theme.fontDisplay
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: Theme.subtext0
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                id: wifiArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        Quickshell.execDetached([Theme.configDir + "/kitty/spawn_kitty.sh", "impala"]);
                        ShellState.closeLauncher();
                    } else {
                        NetworkBackend.toggleWifi();
                    }
                }
            }
        }

        Rectangle {
            Layout.preferredWidth: 38
            Layout.preferredHeight: 38
            radius: 10
            color: sinkHover.containsMouse ? Theme.surface1 : Theme.mantle

            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }

            MaterialIcon {
                anchors.centerIn: parent
                text: "media_output"
                iconSize: 18
                color: sinkHover.containsMouse ? Theme.mauve : Theme.subtext0

                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }
            }

            MouseArea {
                id: sinkHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Audio.cycleSink()
            }
        }

        Rectangle {
            id: volTile
            Layout.preferredWidth: 64
            Layout.preferredHeight: 38
            radius: 10
            readonly property color volAccent: Audio.muted ? Theme.bg : Theme.blue
            color: Audio.muted ? Theme.red : (volHover.containsMouse ? Theme.surface1 : Theme.mantle)

            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }

            Row {
                anchors.centerIn: parent
                spacing: 4

                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: StatusIcons.volumeSymbol(Audio.muted, Audio.volume)
                    iconSize: 16
                    color: volTile.volAccent

                    Behavior on color {
                        ColorAnimation {
                            duration: 150
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Audio.muted ? "MUT" : Math.round(Audio.volume * 100) + "%"
                    font.family: Theme.fontNumber
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: Audio.muted ? Theme.bg : (volHover.containsMouse ? Theme.subtext0 : Theme.subtext1)

                    Behavior on color {
                        ColorAnimation {
                            duration: 150
                        }
                    }
                }
            }

            MouseArea {
                id: volHover
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        Audio.cycleSink();
                    } else {
                        Audio.toggleMute();
                    }
                }
                onWheel: wheel => Audio.adjustVolume(wheel.angleDelta.y > 0 ? 0.03 : -0.03)
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Rectangle {
            id: batTile
            Layout.preferredWidth: 60
            Layout.preferredHeight: 38
            radius: 10
            readonly property color batAccent: {
                if (Power.isCharging || Power.isPluggedIn)
                    return Theme.green;
                if (Power.batteryPct <= 20)
                    return Theme.red;
                return Theme.teal;
            }
            color: Theme.mantle

            Row {
                anchors.centerIn: parent
                spacing: 4

                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: StatusIcons.batterySymbol(Power.isPluggedIn, Power.isCharging, Power.batteryPct)
                    iconSize: 16
                    color: batTile.batAccent
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Power.batteryPct + "%"
                    font.family: Theme.fontNumber
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: (Power.isCharging || Power.isPluggedIn || Power.batteryPct <= 20) ? batTile.batAccent : Theme.subtext1
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            radius: 10
            color: btArea.containsMouse ? Theme.surface1 : Theme.mantle

            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 4

                MaterialIcon {
                    text: Bt.powered ? (Bt.connected ? "bluetooth_connected" : "bluetooth") : "bluetooth_disabled"
                    iconSize: 16
                    color: Bt.powered ? (Bt.connected ? Theme.blue : Theme.subtext1) : Theme.overlay1
                }

                Text {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    text: Bt.deviceName
                    textFormat: Text.PlainText
                    font.family: Theme.fontDisplay
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: Theme.subtext0
                    elide: Text.ElideRight
                }

                Row {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2
                    visible: Bt.connected

                    MaterialIcon {
                        iconSize: 16
                        anchors.verticalCenter: parent.verticalCenter
                        color: (Bt.batteryPct >= 0 && Bt.batteryPct <= 20) ? Theme.red : Theme.blue
                        text: StatusIcons.bluetoothBatterySymbol(Bt.batteryPct)
                    }

                    Text {
                        visible: Bt.batteryText.length > 0
                        font.family: Theme.fontNumber
                        font.pixelSize: 11
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                        color: (Bt.batteryPct >= 0 && Bt.batteryPct <= 20) ? Theme.red : Theme.blue
                        text: Bt.batteryText
                    }
                }
            }

            MouseArea {
                id: btArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        Bt.openManager();
                        ShellState.closeLauncher();
                    } else {
                        Bt.togglePower();
                    }
                }
            }
        }
    }
}
