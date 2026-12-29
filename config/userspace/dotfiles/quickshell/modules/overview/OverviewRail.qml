import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

PanelWindow {
  id: overviewRail

  readonly property real railWidth: 56
  readonly property real edgeMargin: 4
  readonly property real railRadius: 14
  readonly property bool isOpen: Niri.overviewOpen
  readonly property real closedOffset: railWidth + edgeMargin + 20

  property bool _slidIn: false

  visible: false
  implicitWidth: railWidth + edgeMargin
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore

  anchors {
    top: true
    bottom: true
    right: true
  }

  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "quickshell:overview-rail"
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  mask: Region {
    item: overviewRail.visible ? panelRect : null
  }

  function _beginOpen() {
    closeHideTimer.stop();
    var targetScr = Niri.activeScreen;
    if (targetScr) overviewRail.screen = targetScr;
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
      if (overviewRail.isOpen) overviewRail._slidIn = true;
    }
  }

  Timer {
    id: closeHideTimer
    interval: 400
    repeat: false
    onTriggered: {
      if (!overviewRail.isOpen) overviewRail.visible = false;
    }
  }

  Rectangle {
    id: panelRect
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    anchors.right: parent.right
    anchors.topMargin: overviewRail.edgeMargin
    anchors.bottomMargin: overviewRail.edgeMargin
    anchors.rightMargin: overviewRail.edgeMargin
    width: overviewRail.railWidth
    radius: overviewRail.railRadius
    color: Theme.bg
    clip: true

    transform: Translate {
      x: overviewRail._slidIn ? 0 : overviewRail.closedOffset

      Behavior on x {
        NumberAnimation {
          duration: 380
          easing.type: Easing.BezierSpline
          easing.bezierCurve: [0.04, 0.88, 0.08, 1.0, 1.0, 1.0]
        }
      }
    }

    Loader {
      anchors.fill: parent
      active: overviewRail.visible
      sourceComponent: SideRail {
        anchors.fill: parent
        railActive: overviewRail.visible
      }
    }
  }
}
