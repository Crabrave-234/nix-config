import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

PanelWindow {
    id: drawerWindow

    property string side: "left"
    property real drawerWidth: 420
    property real drawerRadius: 10
    property real edgeMargin: 6
    property string layerNamespace: "quickshell:drawer"
    property bool isOpen: false
    property color drawerColor: Theme.bg
    property bool clipPanel: true

    default property alias drawerContent: contentContainer.data
    signal closeRequested()

    property bool _slidIn: false
    readonly property bool panelOpen: _slidIn
    readonly property real closedOffset: side === "left"
        ? -(drawerWidth + edgeMargin + 20)
        : (drawerWidth + edgeMargin + 20)

    visible: false
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: Hypr.hasFullscreenFor(drawerWindow.screen) ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: layerNamespace
    WlrLayershell.keyboardFocus: visible ? (isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand) : WlrKeyboardFocus.None

    function _beginOpen() {
        closeHideTimer.stop();
        var targetScr = Hypr.activeScreen;
        if (targetScr) drawerWindow.screen = targetScr;
        visible = true;
        _slidIn = false;
        openAnimTrigger.restart();
    }

    onIsOpenChanged: {
        if (isOpen) {
            _beginOpen();
        } else {
            openAnimTrigger.stop();
            _slidIn = false;
            closeHideTimer.restart();
        }
    }

    Component.onCompleted: {
        if (isOpen && !visible) {
            _beginOpen();
        }
    }

    Timer {
        id: openAnimTrigger
        interval: 1
        repeat: false
        onTriggered: {
            if (drawerWindow.isOpen) drawerWindow._slidIn = true;
        }
    }

    Timer {
        id: closeHideTimer
        interval: 400
        repeat: false
        onTriggered: {
            if (!drawerWindow.isOpen) drawerWindow.visible = false;
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: drawerWindow.visible && drawerWindow.isOpen
        onActivated: drawerWindow.closeRequested()
    }

    MouseArea {
        anchors.fill: parent
        onClicked: drawerWindow.closeRequested()
    }

    Rectangle {
        id: panelRect
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: drawerWindow.side === "left" ? parent.left : undefined
        anchors.right: drawerWindow.side === "right" ? parent.right : undefined
        anchors.topMargin: drawerWindow.edgeMargin
        anchors.bottomMargin: drawerWindow.edgeMargin
        anchors.leftMargin: drawerWindow.side === "left" ? drawerWindow.edgeMargin : 0
        anchors.rightMargin: drawerWindow.side === "right" ? drawerWindow.edgeMargin : 0
        width: drawerWindow.drawerWidth
        radius: drawerWindow.drawerRadius
        color: drawerWindow.drawerColor
        clip: drawerWindow.clipPanel

        transform: Translate {
            x: drawerWindow._slidIn ? 0 : drawerWindow.closedOffset

            Behavior on x {
                NumberAnimation {
                    duration: 380
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.04, 0.88, 0.08, 1.0, 1.0, 1.0]
                }
            }
        }

        MouseArea {
            anchors.fill: parent
        }

        Item {
            id: contentContainer
            anchors.fill: parent
        }
    }
}
