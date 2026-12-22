import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.services
import qs.components

Item {
    id: lockSurface

    component AmbientGlow: Shape {
        id: glowShape
        property color glowColor: Theme.blue
        property real glowAlpha: 0.16

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: glowShape.width * 0.5
                centerY: glowShape.height * 0.5
                focalX: glowShape.width * 0.5
                focalY: glowShape.height * 0.5
                centerRadius: glowShape.width * 0.48
                GradientStop { position: 0.0; color: Qt.rgba(glowShape.glowColor.r, glowShape.glowColor.g, glowShape.glowColor.b, glowShape.glowAlpha) }
                GradientStop { position: 0.52; color: Qt.rgba(glowShape.glowColor.r, glowShape.glowColor.g, glowShape.glowColor.b, glowShape.glowAlpha * 0.28) }
                GradientStop { position: 1.0; color: "transparent" }
            }
            startX: 0
            startY: 0
            PathLine { x: glowShape.width; y: 0 }
            PathLine { x: glowShape.width; y: glowShape.height }
            PathLine { x: 0; y: glowShape.height }
            PathLine { x: 0; y: 0 }
        }
    }

    property var lockBridge: null

    readonly property date currentTime: lockBridge ? lockBridge.currentTime : new Date()
    readonly property string loggedInUser: lockBridge ? lockBridge.loggedInUser : ""
    readonly property string passwordBuffer: lockBridge ? lockBridge.passwordBuffer : ""
    readonly property bool isAuthenticating: lockBridge ? lockBridge.isAuthenticating : false
    readonly property bool pamFailed: lockBridge ? lockBridge.pamFailed : false
    readonly property bool capsLockOn: lockBridge ? lockBridge.capsLockOn : false

    readonly property string currentHour: Qt.formatDateTime(currentTime, "HH")
    readonly property string currentMinute: Qt.formatDateTime(currentTime, "mm")
    readonly property string currentDate: Qt.formatDateTime(currentTime, "dddd · MMMM d").toUpperCase()

    property bool _contentActive: true

    function playShake() {
        authCard.triggerShake();
    }

    function playUnlock() {
        _contentActive = false;
        lockAnimation.stop();
        unlockAnimation.restart();
    }

    RevealAnim {
        targetItem: statusBar
        targetSlide: statusBarSlide
        active: lockSurface._contentActive
        delayMs: 70
        offsetX: 0
        offsetY: -22
        slideDuration: 620
        fadeDuration: 560
        closeDuration: 320
        slideOvershoot: 0.75
    }
    RevealAnim {
        targetItem: heroBlock
        targetSlide: heroSlide
        active: lockSurface._contentActive
        delayMs: 40
        offsetX: -38
        offsetY: 0
        slideDuration: 760
        fadeDuration: 620
        closeDuration: 380
        slideOvershoot: 0.75
    }
    RevealAnim {
        targetItem: rightDock
        targetSlide: dockSlide
        active: lockSurface._contentActive
        delayMs: 100
        offsetX: 0
        offsetY: 34
        slideDuration: 740
        fadeDuration: 580
        closeDuration: 380
        slideOvershoot: 1.05
    }

    ParallelAnimation {
        id: lockAnimation
        running: true

        NumberAnimation {
            target: backdropLayer
            property: "opacity"
            from: 0.0
            to: 1.0
            duration: 540
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.08, 0.92, 0.18, 1.0, 1.0, 1.0]
        }
        NumberAnimation {
            target: backdropScale
            property: "xScale"
            from: 1.09
            to: 1.03
            duration: 920
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.05, 0.94, 0.14, 1.0, 1.0, 1.0]
        }
        NumberAnimation {
            target: backdropScale
            property: "yScale"
            from: 1.09
            to: 1.03
            duration: 920
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.05, 0.94, 0.14, 1.0, 1.0, 1.0]
        }
    }

    ParallelAnimation {
        id: unlockAnimation

        NumberAnimation {
            target: backdropLayer
            property: "opacity"
            to: 0.0
            duration: 420
            easing.type: Easing.InCubic
        }
        NumberAnimation {
            target: backdropScale
            property: "xScale"
            to: 1.08
            duration: 420
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.65, 0.0, 0.25, 1.0, 1.0, 1.0]
        }
        NumberAnimation {
            target: backdropScale
            property: "yScale"
            to: 1.08
            duration: 420
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.65, 0.0, 0.25, 1.0, 1.0, 1.0]
        }
    }

    Item {
        id: backdropLayer
        anchors.fill: parent
        opacity: 0.0

        transform: Scale {
            id: backdropScale
            origin.x: backdropLayer.width * 0.5
            origin.y: backdropLayer.height * 0.5
            xScale: 1.09
            yScale: 1.09
        }

        Image {
            id: wallpaperSource
            anchors.fill: parent
            source: Theme.currentWallpaperUrl
            sourceSize.width: Math.max(1, Math.round(lockSurface.width / 2))
            sourceSize.height: Math.max(1, Math.round(lockSurface.height / 2))
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: false
        }

        MultiEffect {
            anchors.fill: parent
            source: wallpaperSource
            blurEnabled: true
            blur: 1.0
            blurMax: 52
            brightness: -0.04
            saturation: 0.88
            visible: wallpaperSource.status === Image.Ready
            opacity: visible ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation {
                    duration: 500
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.1, 0.9, 0.2, 1.0, 1.0, 1.0]
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            visible: wallpaperSource.status !== Image.Ready
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.surface0 }
                GradientStop { position: 1.0; color: Theme.bg }
            }
        }

        AmbientGlow {
            width: Math.max(760, lockSurface.width * 0.56)
            height: width
            anchors.left: parent.left
            anchors.leftMargin: -width * 0.34
            anchors.bottom: parent.bottom
            anchors.bottomMargin: -height * 0.34
            glowColor: Theme.blue
            glowAlpha: 0.16
        }

        AmbientGlow {
            width: Math.max(680, lockSurface.width * 0.48)
            height: width
            anchors.right: parent.right
            anchors.rightMargin: -width * 0.30
            anchors.top: parent.top
            anchors.topMargin: -height * 0.30
            glowColor: Theme.mauve
            glowAlpha: 0.12
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.44) }
                GradientStop { position: 0.42; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.16) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.78) }
            }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.42) }
                GradientStop { position: 0.48; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.04) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.26) }
            }
        }
    }

    Item {
        id: keyListener
        anchors.fill: parent
        focus: true
        Component.onCompleted: forceActiveFocus()
        Keys.onPressed: event => {
            if (lockSurface.lockBridge) lockSurface.lockBridge.forwardKey(event);
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {
            statusBar.armedAction = "";
            keyListener.forceActiveFocus();
        }
    }


    StatusBar {
        id: statusBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: Math.round(Math.max(20, lockSurface.height * 0.026))
        anchors.leftMargin: Math.round(Math.max(28, lockSurface.width * 0.028))
        anchors.rightMargin: Math.round(Math.max(28, lockSurface.width * 0.028))
        opacity: 0.0
        z: 6

        transform: Translate {
            id: statusBarSlide
            y: -22
        }

        onInteractionCompleted: keyListener.forceActiveFocus()
    }

    Item {
        id: heroBlock
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: Math.round(Math.max(44, lockSurface.width * 0.045))
        anchors.bottomMargin: Math.round(Math.max(48, lockSurface.height * 0.075))
        width: Math.ceil(heroCol.implicitWidth)
        height: Math.ceil(heroCol.implicitHeight)
        transformOrigin: Item.BottomLeft
        opacity: 0.0
        z: 3

        transform: Translate {
            id: heroSlide
            x: -38
        }

        Column {
            id: heroCol
            spacing: 10

            Text {
                text: lockSurface.currentDate
                textFormat: Text.PlainText
                font.family: Theme.fontDisplay
                font.pixelSize: 13
                font.weight: Font.DemiBold
                font.letterSpacing: 3.2
                color: Theme.subtext1
            }

            Item {
                id: clockCanvas
                width: Math.max(hourDisplay.implicitWidth, 36 + minuteDisplay.implicitWidth)
                height: minuteDisplay.y + minuteDisplay.implicitHeight

                Text {
                    id: hourDisplay
                    anchors.left: parent.left
                    anchors.top: parent.top
                    text: lockSurface.currentHour
                    textFormat: Text.PlainText
                    font.family: Theme.fontClock
                    font.pixelSize: Math.round(Math.max(96, Math.min(148, lockSurface.height * 0.132)))
                    font.weight: Font.Black
                    font.letterSpacing: -4
                    lineHeight: 0.85
                    lineHeightMode: Text.ProportionalHeight
                    color: Theme.subtext0
                }

                Rectangle {
                    id: clockNotchBar
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: minuteDisplay.verticalCenter
                    width: 4
                    height: Math.round(minuteDisplay.implicitHeight * 0.54)
                    radius: 2
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.blue }
                        GradientStop { position: 1.0; color: Theme.mauve }
                    }
                }

                Text {
                    id: minuteDisplay
                    anchors.left: parent.left
                    anchors.leftMargin: 36
                    anchors.top: hourDisplay.bottom
                    anchors.topMargin: -Math.round(hourDisplay.font.pixelSize * 0.18)
                    text: lockSurface.currentMinute
                    textFormat: Text.PlainText
                    font.family: Theme.fontClock
                    font.pixelSize: Math.round(Math.max(96, Math.min(148, lockSurface.height * 0.132)))
                    font.weight: Font.ExtraLight
                    font.letterSpacing: -3
                    lineHeight: 0.85
                    lineHeightMode: Text.ProportionalHeight
                    color: Qt.rgba(Theme.subtext0.r, Theme.subtext0.g, Theme.subtext0.b, 0.90)
                }
            }
        }
    }

    Column {
        id: rightDock
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: Math.round(Math.max(44, lockSurface.width * 0.045))
        anchors.bottomMargin: Math.round(Math.max(48, lockSurface.height * 0.075))
        width: 410
        spacing: 14
        transformOrigin: Item.BottomRight
        opacity: 0.0
        z: 4

        transform: Translate {
            id: dockSlide
            y: 34
        }

        Item {
            id: mediaWrap
            width: 410
            height: (Media.hasActiveMedia && lockMediaCardLoader.item)
                ? Math.ceil(lockMediaCardLoader.item.implicitHeight)
                : 0
            clip: true
            opacity: Media.hasActiveMedia ? 1.0 : 0.0
            visible: height > 1

            Behavior on height {
                NumberAnimation {
                    duration: 460
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.06, 0.94, 0.14, 1.0, 1.0, 1.0]
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: 360
                    easing.type: Easing.OutCubic
                }
            }

            Loader {
                id: lockMediaCardLoader
                active: Media.hasActiveMedia || mediaWrap.visible

                sourceComponent: MediaCard {
                    width: 410
                    radius: 24
                    contentPadding: 18
                    itemSpacing: 12
                    artSize: 60
                    artRadius: 14
                    switchRadius: 8
                    titleFontSize: 15
                    artistFontSize: 12
                    timeFontSize: 11
                    playButtonSize: 42
                    skipButtonSize: 30
                    skipIconSize: 17
                    playIconSize: 17
                    player: Media.activePlayer
                    availablePlayersCount: Media.availablePlayers.length
                    onCycleSourceRequested: Media.cycleSource()
                    onInteractionCompleted: keyListener.forceActiveFocus()
                }
            }
        }

        AuthCard {
            id: authCard
            width: 410
            loggedInUser: lockSurface.loggedInUser
            passwordBuffer: lockSurface.passwordBuffer
            isAuthenticating: lockSurface.isAuthenticating
            pamFailed: lockSurface.pamFailed
            capsLockOn: lockSurface.capsLockOn
            onSubmitRequested: {
                if (lockSurface.lockBridge) lockSurface.lockBridge.forwardSubmit();
            }
            onInteractionCompleted: keyListener.forceActiveFocus()
        }
    }
}
