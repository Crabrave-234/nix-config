import QtQuick
import Quickshell
import M3Shapes
import qs.services

Item {
    id: clockRoot

    property bool active: true
    property int dialSize: 138

    implicitWidth: dialSize
    implicitHeight: dialSize

    SystemClock {
        id: wallClock
        precision: SystemClock.Seconds
        enabled: clockRoot.active
    }

    readonly property date currentTime: wallClock.date || new Date()
    readonly property real hourAngle: ((currentTime.getHours() % 12) + currentTime.getMinutes() / 60.0) * 30.0
    readonly property real minuteAngle: (currentTime.getMinutes() + currentTime.getSeconds() / 60.0) * 6.0
    readonly property real secondAngle: currentTime.getSeconds() * 6.0

    MaterialShape {
        anchors.fill: parent
        shape: MaterialShape.Cookie12Sided
        color: Theme.mantle
    }

    Repeater {
        model: 12
        delegate: Rectangle {
            required property int index
            readonly property bool isCardinal: (index % 3) === 0
            readonly property real rad: (index * 30 - 90) * Math.PI / 180.0
            readonly property real markerRadius: clockRoot.dialSize * 0.375
            width: isCardinal ? 5 : 3
            height: width
            radius: width / 2
            color: isCardinal ? Theme.subtext1 : Theme.surface2
            x: (clockRoot.width / 2) + Math.cos(rad) * markerRadius - (width / 2)
            y: (clockRoot.height / 2) + Math.sin(rad) * markerRadius - (height / 2)
        }
    }

    Rectangle {
        width: 6
        height: clockRoot.dialSize * 0.25
        radius: 3
        color: Theme.subtext0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.verticalCenter
        transformOrigin: Item.Bottom
        rotation: clockRoot.hourAngle
        antialiasing: true
    }

    Rectangle {
        width: 4
        height: clockRoot.dialSize * 0.35
        radius: 2
        color: Theme.blue
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.verticalCenter
        transformOrigin: Item.Bottom
        rotation: clockRoot.minuteAngle
        antialiasing: true
    }

    Rectangle {
        width: 2
        height: clockRoot.dialSize * 0.38
        radius: 1
        color: Theme.peach
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.verticalCenter
        transformOrigin: Item.Bottom
        rotation: clockRoot.secondAngle
        antialiasing: true
    }

    Rectangle {
        width: 10
        height: 10
        radius: 5
        anchors.centerIn: parent
        color: Theme.peach
        border.width: 2
        border.color: Theme.mantle
    }
}
