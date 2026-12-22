import QtQuick
import QtQuick.Layouts
import M3Shapes
import qs.services
import qs.components
import servicecore 1.0

Item {
    id: osdContent
    anchors.fill: parent

    // Volume & Brightness OSD Contents
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 15
        anchors.rightMargin: 15
        spacing: 6
        readonly property bool isBrightness: OsdState.osdMode === "brightness"
        readonly property color accentColor: isBrightness ? Theme.lavender
            : (Audio.muted ? Theme.red : Theme.blue)

        opacity: OsdState.osdMode !== "mic" ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        MaterialIcon {
            iconSize: 28
            color: parent.accentColor
            Layout.alignment: Qt.AlignVCenter
            text: parent.isBrightness
                ? StatusIcons.brightnessSymbol(OsdState.brightnessPct)
                : StatusIcons.volumeSymbol(Audio.muted, Audio.volume)
        }
        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            Layout.alignment: Qt.AlignVCenter
            font.family: Theme.fontOsd
            font.pixelSize: 26
            color: parent.accentColor
            text: parent.isBrightness
                ? OsdState.brightnessPct + "%"
                : (Audio.muted ? "0%" : Math.round(Audio.volume * 100) + "%")
        }
    }

    // Mic OSD Contents
    Item {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        opacity: OsdState.osdMode === "mic" ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        Item {
            anchors.centerIn: parent
            width: 34
            height: 34

            MaterialShape {
                anchors.fill: parent
                shape: Audio.micMuted ? MaterialShape.Slanted : MaterialShape.Square
                animationDuration: 250
                animationEasing.type: Easing.OutBack
                color: Theme.surface1
                strokeWidth: 0
            }

            MaterialIcon {
                anchors.centerIn: parent
                iconSize: 18
                color: Audio.micMuted ? Theme.maroon : Theme.green
                text: Audio.micMuted ? "mic_off" : "mic"
            }
        }
    }
}
