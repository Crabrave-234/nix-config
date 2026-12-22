import QtQuick
import qs.services

Rectangle {
    id: btn

    property string iconText: ""
    property int iconSize: 15
    property real fillValue: 0
    property real buttonSize: 26
    property real restRadius: 8
    property color accentColor: Theme.blue
    property color restColor: Theme.transparent
    property color restIconColor: accentColor
    property bool activeState: false

    signal triggered()

    readonly property bool highlighted: activeState || btnMouse.containsMouse

    width: buttonSize
    height: buttonSize
    implicitWidth: buttonSize
    implicitHeight: buttonSize
    radius: highlighted ? (buttonSize / 2) : restRadius
    color: highlighted ? accentColor : restColor

    Behavior on radius { NumberAnimation { duration: 150 } }
    Behavior on color { ColorAnimation { duration: 150 } }

    MaterialIcon {
        anchors.fill: parent
        text: btn.iconText
        iconSize: btn.iconSize
        fillValue: btn.fillValue
        color: btn.highlighted ? Theme.bg : btn.restIconColor

        Behavior on color { ColorAnimation { duration: 150 } }
    }

    MouseArea {
        id: btnMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.triggered()
    }
}
