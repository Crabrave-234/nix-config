import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

Rectangle {
    id: swCard

    implicitHeight: 54
    radius: 12
    color: Theme.mantle

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 8
        spacing: 7

        RowLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2

            MaterialIcon {
              text: "timer"
              iconSize: 20
              color: Theme.blue
            }

            Text {
                text: ShellState.stopwatch.formatted
                textFormat: Text.PlainText
                font.family: Theme.fontNumber
                font.pixelSize: 16
                font.weight: Font.Bold
                color: ShellState.stopwatch.running ? Theme.green : Theme.subtext0
            }
        }

        Row {
            Layout.alignment: Qt.AlignVCenter
            spacing: 4

            IconToggleButton {
                iconSize: 14
                restColor: Theme.surface1
                iconText: ShellState.stopwatch.running ? "pause" : "play_arrow"
                accentColor: ShellState.stopwatch.running ? Theme.yellow : Theme.green
                activeState: ShellState.stopwatch.running
                onTriggered: ShellState.stopwatch.toggle()
            }

            IconToggleButton {
                iconSize: 14
                restColor: Theme.surface1
                iconText: "replay"
                accentColor: Theme.red
                restIconColor: Theme.subtext0
                onTriggered: ShellState.stopwatch.reset()
            }
        }
    }
}
