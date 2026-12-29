import QtQuick
import qs.components

Item {
  id: dashRoot

  required property bool panelOpen

  NotificationList {
    id: notifHistory
    anchors.fill: parent
    transformOrigin: Item.Left
    transform: Translate { id: historySlide }
  }

  RevealAnim {
    targetItem: notifHistory
    targetSlide: historySlide
    active: dashRoot.panelOpen
    delayMs: 60
    offsetX: -48
    slideDuration: 380
    fadeDuration: 230
    slideOvershoot: 0.85
  }
}
