import QtQuick
import M3Shapes
import qs.services
import qs.components

Rectangle {
    id: pillRoot

    required property string passwordBuffer
    required property bool isAuthenticating
    required property bool pamFailed
    required property bool capsLockOn
    required property string placeholderLabel

    signal submitRequested()
    signal interactionCompleted()

    readonly property var shapeQueue: [
        MaterialShape.Cookie4Sided,
        MaterialShape.Clover4Leaf,
        MaterialShape.Flower,
        MaterialShape.PuffyDiamond,
        MaterialShape.Ghostish,
        MaterialShape.Slanted,
        MaterialShape.Diamond,
        MaterialShape.Gem,
        MaterialShape.Pill,
        MaterialShape.Cookie6Sided,
        MaterialShape.Circle
    ]

    function triggerShake() {
        shakeAnimation.restart();
    }

    onPasswordBufferChanged: {
        var targetLen = passwordBuffer.length;
        while (dotsModel.count < targetLen) {
            var idx = dotsModel.count;
            dotsModel.append({
                shapeType: shapeQueue[idx % shapeQueue.length] ?? MaterialShape.Cookie4Sided
            });
        }
        while (dotsModel.count > targetLen) {
            dotsModel.remove(dotsModel.count - 1, 1);
        }
    }

    ListModel {
        id: dotsModel
    }

    implicitWidth: 362
    implicitHeight: 52
    radius: 14
    color: {
        if (pillRoot.pamFailed) return Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16);
        return Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.56);
    }

    Behavior on color { ColorAnimation { duration: 180 } }

    transform: Translate {
        id: pillTranslate
        x: 0
    }

    SequentialAnimation {
        id: shakeAnimation
        NumberAnimation { target: pillTranslate; property: "x"; from: 0; to: -13; duration: 42; easing.type: Easing.OutQuad }
        NumberAnimation { target: pillTranslate; property: "x"; to: 13; duration: 75; easing.type: Easing.InOutQuad }
        NumberAnimation { target: pillTranslate; property: "x"; to: -8; duration: 65; easing.type: Easing.InOutQuad }
        NumberAnimation { target: pillTranslate; property: "x"; to: 7; duration: 60; easing.type: Easing.InOutQuad }
        NumberAnimation { target: pillTranslate; property: "x"; to: 0; duration: 55; easing.type: Easing.OutQuad }
    }

    Item {
        anchors.left: parent.left
        anchors.leftMargin: 9
        anchors.verticalCenter: parent.verticalCenter
        width: 34
        height: 34

        MaterialShape {
            id: statusShape
            anchors.fill: parent
            shape: pillRoot.pamFailed
                ? MaterialShape.Ghostish
                : (pillRoot.isAuthenticating
                    ? MaterialShape.Cookie6Sided
                    : (pillRoot.capsLockOn
                        ? MaterialShape.Slanted
                        : (pillRoot.passwordBuffer.length > 0 ? MaterialShape.Square : MaterialShape.Cookie4Sided)))
            animationDuration: 300
            animationEasing.type: Easing.OutBack
            animationEasing.overshoot: 1.2
            color: pillRoot.pamFailed
                ? Theme.red
                : (pillRoot.isAuthenticating
                    ? Theme.blue
                    : (pillRoot.capsLockOn
                        ? Theme.yellow
                        : (pillRoot.passwordBuffer.length > 0 ? Theme.blue : Theme.surface1)))

            Behavior on color { ColorAnimation { duration: 180 } }

            NumberAnimation {
                target: statusShape
                property: "rotation"
                from: 0
                to: 360
                duration: 4200
                loops: Animation.Infinite
                running: pillRoot.isAuthenticating
                onRunningChanged: {
                    if (!running) statusShape.rotation = 0;
                }
            }
        }

        MaterialIcon {
            anchors.centerIn: parent
            text: pillRoot.isAuthenticating ? "" : (pillRoot.pamFailed ? "error" : (pillRoot.capsLockOn ? "keyboard_capslock" : "lock"))
            color: (pillRoot.pamFailed || pillRoot.isAuthenticating || pillRoot.passwordBuffer.length > 0 || pillRoot.capsLockOn)
                ? Theme.bg
                : Theme.subtext1
            iconSize: 15
        }
    }

    Item {
        anchors.left: parent.left
        anchors.leftMargin: 52
        anchors.right: parent.right
        anchors.rightMargin: 52
        anchors.verticalCenter: parent.verticalCenter
        height: 18
        clip: true

        Text {
            id: placeholderText
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            textFormat: Text.PlainText
            visible: pillRoot.passwordBuffer.length === 0
            text: pillRoot.isAuthenticating ? "Verifying credentials..." : pillRoot.placeholderLabel
            font.family: Theme.fontDisplay
            font.pixelSize: 13
            font.weight: Font.Normal
            color: pillRoot.pamFailed ? Theme.red : Theme.overlay1
        }

        ListView {
            id: charList
            anchors.centerIn: parent
            width: Math.min(parent.width, implicitWidth)
            height: parent.height
            implicitWidth: count > 0 ? (count * 12 + (count - 1) * 4) : 0
            orientation: Qt.Horizontal
            spacing: 4
            interactive: false
            clip: true
            visible: pillRoot.passwordBuffer.length > 0
            model: dotsModel
            onCountChanged: positionViewAtEnd()

            delegate: Item {
                required property int shapeType
                width: 12
                height: 18

                MaterialShape {
                    anchors.centerIn: parent
                    width: 11
                    height: 11
                    shape: pillRoot.pamFailed ? MaterialShape.Diamond : shapeType
                    animationDuration: 240
                    animationEasing.type: Easing.OutBack
                    animationEasing.overshoot: 1.25
                    color: pillRoot.pamFailed
                        ? Theme.red
                        : (pillRoot.isAuthenticating ? Theme.blue : Theme.subtext0)

                    NumberAnimation on scale {
                        from: 0.1
                        to: 1.0
                        duration: 160
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.3
                    }

                    Behavior on color { ColorAnimation { duration: 120 } }
                }
            }
        }
    }

    Rectangle {
        id: submitBtn
        anchors.right: parent.right
        anchors.rightMargin: 9
        anchors.verticalCenter: parent.verticalCenter
        width: 34
        height: 34
        radius: submitMouse.containsMouse ? 17 : 10
        color: submitMouse.containsMouse ? Theme.blue : Theme.surface1
        opacity: (pillRoot.passwordBuffer.length > 0 && !pillRoot.isAuthenticating) ? 1.0 : 0.0
        scale: opacity
        enabled: opacity > 0.5

        Behavior on radius { NumberAnimation { duration: 150 } }
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

        MaterialIcon {
            anchors.fill: parent
            text: "keyboard_return"
            iconSize: 16
            color: submitMouse.containsMouse ? Theme.bg : Theme.subtext0

            Behavior on color { ColorAnimation { duration: 150 } }
        }

        MouseArea {
            id: submitMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                pillRoot.submitRequested();
                pillRoot.interactionCompleted();
            }
        }
    }
}
