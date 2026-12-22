import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

Scope {
    id: overlaysRoot

    component CornerNotch: Item {
        id: notch

        property string edge: "top"
        required property bool active
        required property real targetW
        required property real targetH

        property real filletFactor: 0.12
        property real slideOffsetX: 30
        property int acceptedButtons: Qt.LeftButton
        property int mouseCursorShape: Qt.ArrowCursor

        default property alias content: notchContent.data

        signal entered
        signal exited
        signal clicked(var mouse)

        readonly property bool isTop: edge === "top"

        anchors.top: isTop ? parent.top : undefined
        anchors.bottom: isTop ? undefined : parent.bottom
        anchors.right: parent.right

        property real morphedW: targetW
        property real morphedH: targetH

        Behavior on morphedW {
            enabled: notch.clampedProgress > 0.05
            NumberAnimation {
                duration: 420
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.24, 0.06, 0.18, 1.0, 1.0, 1.0]
            }
        }

        Behavior on morphedH {
            enabled: notch.clampedProgress > 0.05
            NumberAnimation {
                duration: 420
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.24, 0.06, 0.18, 1.0, 1.0, 1.0]
            }
        }

        property real animProgress: 0.0
        readonly property real clampedProgress: Math.max(0.0, animProgress)
        property bool _mountedReady: false

        Component.onCompleted: Qt.callLater(() => {
            notch._mountedReady = true;
        })

        states: [
            State {
                name: "visible"
                when: notch.active && notch._mountedReady
                PropertyChanges {
                    target: notch
                    animProgress: 1.0
                }
            },
            State {
                name: "hidden"
                when: !notch.active || !notch._mountedReady
                PropertyChanges {
                    target: notch
                    animProgress: 0.0
                }
            }
        ]

        transitions: [
            Transition {
                from: "hidden"
                to: "visible"
                NumberAnimation {
                    target: notch
                    property: "animProgress"
                    to: 1.0
                    duration: 440
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.24, 0.06, 0.18, 1.0, 1.0, 1.0]
                }
            },
            Transition {
                from: "visible"
                to: "hidden"
                NumberAnimation {
                    target: notch
                    property: "animProgress"
                    to: 0.0
                    duration: 260
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.45, 0.0, 0.25, 1.0, 1.0, 1.0]
                }
            }
        ]

        readonly property real currentW: morphedW * clampedProgress
        readonly property real currentH: morphedH
        readonly property real effFillet: Math.min(14, Math.max(0.1, Math.min(currentH * 0.35, currentW * filletFactor)))
        readonly property real notchTopY: Math.max(effFillet, height - currentH)

        width: Math.max(16, currentW + 16)
        height: Math.max(1, currentH + 16)
        visible: notch.active || clampedProgress > 0.01
        z: 5

        MultiEffect {
            source: notchShape
            anchors.fill: notchShape
            shadowEnabled: true
            shadowColor: "#000000"
            shadowBlur: 1
            shadowOpacity: 1
            shadowVerticalOffset: 3
            shadowHorizontalOffset: -3
            visible: notch.clampedProgress > 0.02 && notch.height > 2
            z: 0
        }

        Shape {
            id: notchShape
            anchors.fill: parent
            visible: false
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: "#000000"

                startX: 16 - notch.effFillet
                startY: notch.isTop ? 0 : notch.height

                PathArc {
                    x: 16
                    y: notch.isTop ? notch.effFillet : (notch.height - notch.effFillet)
                    radiusX: notch.effFillet
                    radiusY: notch.effFillet
                    direction: notch.isTop ? PathArc.Clockwise : PathArc.Counterclockwise
                }
                PathLine {
                    x: 16
                    y: notch.isTop ? Math.max(notch.effFillet, notch.currentH - notch.effFillet) : Math.min(notch.height - notch.effFillet, notch.notchTopY + notch.effFillet)
                }
                PathArc {
                    x: 16 + notch.effFillet
                    y: notch.isTop ? notch.currentH : notch.notchTopY
                    radiusX: notch.effFillet
                    radiusY: notch.effFillet
                    direction: notch.isTop ? PathArc.Counterclockwise : PathArc.Clockwise
                }
                PathLine {
                    x: Math.max(16 + notch.effFillet, notch.width - notch.effFillet)
                    y: notch.isTop ? notch.currentH : notch.notchTopY
                }
                PathArc {
                    x: notch.width
                    y: notch.isTop ? (notch.currentH + notch.effFillet) : Math.max(0, notch.notchTopY - notch.effFillet)
                    radiusX: notch.effFillet
                    radiusY: notch.effFillet
                    direction: notch.isTop ? PathArc.Clockwise : PathArc.Counterclockwise
                }
                PathLine {
                    x: notch.width
                    y: notch.isTop ? 0 : notch.height
                }
                PathLine {
                    x: 16 - notch.effFillet
                    y: notch.isTop ? 0 : notch.height
                }
            }
        }

        Item {
            anchors.fill: parent
            clip: true
            z: 2

            Item {
                id: notchContent
                anchors.right: parent.right
                anchors.top: notch.isTop ? parent.top : undefined
                anchors.bottom: notch.isTop ? undefined : parent.bottom
                width: notch.morphedW
                height: notch.morphedH
                visible: notch.clampedProgress > 0.02

                transform: Translate {
                    id: notchSlide
                }

                RevealAnim {
                    targetItem: notchContent
                    targetSlide: notchSlide
                    active: notch.active
                    delayMs: 65
                    offsetX: notch.slideOffsetX
                    slideDuration: 380
                    fadeDuration: 260
                    closeDuration: 190
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: notch.acceptedButtons
                    cursorShape: notch.mouseCursorShape
                    onEntered: notch.entered()
                    onExited: notch.exited()
                    onClicked: mouse => notch.clicked(mouse)
                }
            }
        }
    }

    component OverlayWindow: PanelWindow {
        required property Item maskTarget
        required property string layerNamespace
        property bool anchorTop: true

        anchors {
            top: anchorTop
            bottom: !anchorTop
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: layerNamespace
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region { item: maskTarget && maskTarget.visible ? maskTarget : null }
    }

    Variants {
        model: Quickshell.screens

        delegate: Scope {
            id: screenScope
            required property ShellScreen modelData

            // Toast & Notification Loader
            LazyLoader {
                active: Toast.toastVisible

                OverlayWindow {
                    screen: screenScope.modelData
                    anchorTop: true
                    implicitWidth: 374
                    implicitHeight: 164
                    layerNamespace: "quickshell:toast"
                    maskTarget: topToastContainer

                    CornerNotch {
                        id: topToastContainer
                        edge: "top"
                        active: Toast.toastActive
                        targetW: Toast.toastKind === "notification" ? 350 : 280
                        targetH: (Toast.toastKind === "notification")
                            ? Math.min(140, Math.max(54, toastBody.notifContentHeight + 16))
                            : 46
                        filletFactor: 0.12
                        slideOffsetX: 30
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        mouseCursorShape: (Toast.toastKind === "notification") ? Qt.PointingHandCursor : Qt.ArrowCursor

                        onEntered: Toast.isHovered = true
                        onExited: Toast.isHovered = false
                        onClicked: mouse => {
                            if (Toast.toastKind === "notification") {
                                if (mouse.button === Qt.RightButton)
                                    Toast.dismissCurrent(true);
                                else
                                    Toast.invokeDefaultNotifAction();
                            } else {
                                Toast.dismissCurrent(true);
                            }
                        }

                        NotificationToast {
                            id: toastBody
                        }
                    }
                }
            }

            // OSD Loader
            LazyLoader {
                active: OsdState.osdVisible

                OverlayWindow {
                    screen: screenScope.modelData
                    anchorTop: false
                    implicitWidth: 152
                    implicitHeight: 74
                    layerNamespace: "quickshell:osd"
                    maskTarget: bottomOsdContainer

                    CornerNotch {
                        id: bottomOsdContainer
                        edge: "bottom"
                        active: OsdState.osdActive
                        targetW: OsdState.osdMode === "mic" ? 64 : 125
                        targetH: 57
                        filletFactor: 0.18
                        slideOffsetX: 28

                        onEntered: OsdState.holdOsd()
                        onExited: OsdState.resumeOsd()

                        Osd {}
                    }
                }
            }
        }
    }

    // Caffeine's Lock Disabler Logic
    LazyLoader {
        id: caffeineLoader
        active: Power.caffeineActive

        PanelWindow {
            id: caffeineWin
            screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
            anchors {
                top: true
                left: true
            }
            implicitWidth: 1
            implicitHeight: 1
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:caffeine"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}

            IdleInhibitor {
                window: caffeineWin
                enabled: Power.caffeineActive
            }
        }
    }
}
