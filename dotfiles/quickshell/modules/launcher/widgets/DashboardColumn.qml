import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

Item {
    id: dashRoot

    required property bool panelOpen
    required property bool windowVisible

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        SystemMonitorCard {
            id: systemCard
            Layout.fillWidth: true
            Layout.preferredHeight: 204
            transformOrigin: Item.Left
            transform: Translate { id: systemSlide }
        }

        RowLayout {
            id: dashTopRow
            Layout.fillWidth: true
            spacing: 10
            transformOrigin: Item.Left
            transform: Translate { id: dashTopSlide }

            AnalogClock {
                id: analogClock
                Layout.alignment: Qt.AlignVCenter
                dialSize: 164
                active: dashRoot.windowVisible
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                StopwatchCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54
                }

                WallpaperCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 104
                }
            }
        }

        MediaCard {
            id: mediaCard
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
            contentPadding: 11
            artSize: 44
            playButtonSize: 34
            skipButtonSize: 26
            player: Media.activePlayer
            availablePlayersCount: Media.availablePlayers.length
            onCycleSourceRequested: Media.cycleSource()
            transformOrigin: Item.Left
            transform: Translate { id: mediaSlide }
        }

        NotificationList {
            id: notifHistory
            Layout.fillWidth: true
            Layout.fillHeight: true
            transformOrigin: Item.Left
            transform: Translate { id: historySlide }
        }
    }

    RevealAnim { targetItem: systemCard; targetSlide: systemSlide; active: dashRoot.panelOpen; delayMs: 45; offsetX: -40; slideDuration: 370; fadeDuration: 220; slideOvershoot: 0.85 }
    RevealAnim { targetItem: dashTopRow; targetSlide: dashTopSlide; active: dashRoot.panelOpen; delayMs: 80; offsetX: -52; slideDuration: 390; fadeDuration: 230; slideOvershoot: 0.85 }
    RevealAnim { targetItem: mediaCard; targetSlide: mediaSlide; active: dashRoot.panelOpen; delayMs: 115; offsetX: -64; slideDuration: 410; fadeDuration: 240; slideOvershoot: 0.85 }
    RevealAnim { targetItem: notifHistory; targetSlide: historySlide; active: dashRoot.panelOpen; delayMs: 150; offsetX: -72; slideDuration: 420; fadeDuration: 250; slideOvershoot: 0.85 }
}
