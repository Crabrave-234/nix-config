import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import Quickshell.Services.Mpris
import M3Shapes
import qs.services

Rectangle {
    id: cardRoot

    component SkipButton: Item {
        id: skipBtn
        required property string iconText
        required property bool actionEnabled
        signal triggered()

        Layout.preferredWidth: cardRoot.skipButtonSize
        Layout.preferredHeight: cardRoot.skipButtonSize

        MaterialIcon {
            anchors.centerIn: parent
            text: skipBtn.iconText
            iconSize: cardRoot.skipIconSize
            color: skipBtn.actionEnabled
                ? (skipHover.containsMouse ? Theme.blue : Theme.subtext0)
                : Theme.overlay1
        }

        MouseArea {
            id: skipHover
            anchors.fill: parent
            hoverEnabled: true
            enabled: skipBtn.actionEnabled
            cursorShape: skipBtn.actionEnabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                skipBtn.triggered();
                cardRoot.interactionCompleted();
            }
        }
    }

    property MprisPlayer player: null
    property int availablePlayersCount: 0
    property real contentPadding: 14
    property real itemSpacing: 10
    property real artSize: 50
    property real artRadius: 6
    property real switchRadius: 4
    property int titleFontSize: 14
    property int artistFontSize: 11
    property int timeFontSize: 10
    property real playButtonSize: 38
    property real skipButtonSize: 28
    property int skipIconSize: 16
    property int playIconSize: 20

    signal cycleSourceRequested()
    signal interactionCompleted()

    property real currentPosition: 0.0
    property real seekPosition: 0.0
    property bool isSeeking: false

    readonly property real trackLength: {
        if (!cardRoot.player) return 0.0;
        var len = cardRoot.player.length;
        return (typeof len === "number" && !isNaN(len) && len > 0) ? len : 0.0;
    }
    readonly property bool canSeek: Boolean(cardRoot.player?.canSeek && cardRoot.trackLength > 0)
    readonly property bool canTogglePlay: Boolean(cardRoot.player?.canTogglePlaying)
    readonly property bool canPrev: Boolean(cardRoot.player?.canGoPrevious)
    readonly property bool canNext: Boolean(cardRoot.player?.canGoNext)
    readonly property real displayPosition: isSeeking ? seekPosition : currentPosition
    readonly property string artUrl: cardRoot.player?.trackArtUrl ?? ""
    readonly property bool hasArt: artUrl.length > 0

    function formatTime(sec) {
        if (isNaN(sec) || sec <= 0) return "0:00";
        var totalSec = Math.floor(sec);
        var hours = Math.floor(totalSec / 3600);
        var minutes = Math.floor((totalSec % 3600) / 60);
        var seconds = totalSec % 60;
        var secStr = seconds < 10 ? "0" + seconds : seconds.toString();
        if (hours > 0) {
            var minStr = minutes < 10 ? "0" + minutes : minutes.toString();
            return hours.toString() + ":" + minStr + ":" + secStr;
        }
        return minutes.toString() + ":" + secStr;
    }

    function syncPosition() {
        if (cardRoot.player) {
            cardRoot.currentPosition = cardRoot.player.position;
        } else {
            cardRoot.currentPosition = 0.0;
        }
    }

    function applySeek(targetPos) {
        if (!cardRoot.player || !cardRoot.player.canSeek) return;
        const clamped = Math.max(0.0, Math.min(cardRoot.trackLength, targetPos));
        if (cardRoot.player.positionSupported) {
            cardRoot.player.position = clamped;
            cardRoot.currentPosition = clamped;
        } else {
            cardRoot.player.seek(clamped - (cardRoot.player.position ?? 0.0));
        }
    }

    onPlayerChanged: syncPosition()
    onVisibleChanged: {
        if (visible) syncPosition();
    }

    Timer {
        interval: 1000
        running: Boolean(cardRoot.player && cardRoot.player.isPlaying && cardRoot.visible && !cardRoot.isSeeking)
        repeat: true
        onTriggered: cardRoot.syncPosition()
    }

    Connections {
        target: cardRoot.player
        enabled: cardRoot.visible
        ignoreUnknownSignals: true
        function onPositionChanged() {
            if (!cardRoot.isSeeking) cardRoot.syncPosition();
        }
        function onPlaybackStateChanged() { cardRoot.syncPosition(); }
        function onTrackTitleChanged() { cardRoot.syncPosition(); }
    }

    implicitWidth: 356
    implicitHeight: Math.ceil(contentCol.implicitHeight) + (cardRoot.contentPadding * 2)
    radius: 12
    color: Theme.mantle

    HoverHandler {
        id: cardHover
    }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: cardRoot.contentPadding
        spacing: cardRoot.itemSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            RowLayout {
                spacing: 6

                MaterialIcon {
                    text: "music_note"
                    iconSize: 13
                    color: (cardRoot.player && cardRoot.player.isPlaying) ? Theme.blue : Theme.overlay1
                }

                Text {
                    text: cardRoot.player?.identity ? cardRoot.player.identity.toUpperCase() : "MEDIA"
                    textFormat: Text.PlainText
                    font.family: Theme.fontDisplay
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: Theme.subtext1
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                visible: cardRoot.availablePlayersCount > 1
                implicitWidth: sourceSwitchRow.implicitWidth + 14
                implicitHeight: 22
                radius: cardRoot.switchRadius
                color: sourceChipHover.containsMouse
                    ? Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.22)
                    : Qt.rgba(Theme.surface1.r, Theme.surface1.g, Theme.surface1.b, 0.70)

                RowLayout {
                    id: sourceSwitchRow
                    anchors.centerIn: parent
                    spacing: 4

                    MaterialIcon {
                        text: "swap_horiz"
                        iconSize: 12
                        color: sourceChipHover.containsMouse ? Theme.blue : Theme.subtext1
                    }

                    Text {
                        text: "Switch"
                        textFormat: Text.PlainText
                        font.family: Theme.fontDisplay
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        color: sourceChipHover.containsMouse ? Theme.blue : Theme.subtext1
                    }
                }

                MouseArea {
                    id: sourceChipHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        cardRoot.cycleSourceRequested();
                        cardRoot.interactionCompleted();
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            ClippingRectangle {
                Layout.preferredWidth: cardRoot.artSize
                Layout.preferredHeight: cardRoot.artSize
                radius: cardRoot.artRadius
                color: Qt.rgba(Theme.surface1.r, Theme.surface1.g, Theme.surface1.b, 0.72)

                Image {
                    anchors.fill: parent
                    source: (cardRoot.hasArt && cardRoot.visible) ? cardRoot.artUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 120
                    sourceSize.height: 120
                    asynchronous: true
                    visible: cardRoot.hasArt && cardRoot.visible
                } 

                MaterialIcon {
                    anchors.centerIn: parent
                    text: "music_note"
                    iconSize: Math.round(cardRoot.artSize * 0.5)
                    color: Theme.blue
                    visible: !cardRoot.hasArt
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: cardRoot.player?.trackTitle ? cardRoot.player.trackTitle : "No Media Playing"
                    textFormat: Text.PlainText
                    font.family: Theme.fontDisplay
                    font.pixelSize: cardRoot.titleFontSize
                    font.weight: Font.DemiBold
                    color: Theme.subtext0
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: {
                        if (!cardRoot.player) return "";
                        if (cardRoot.player.trackArtist && cardRoot.player.trackArtist.length > 0) {
                            return cardRoot.player.trackArtist;
                        }
                        return cardRoot.player.identity ?? "";
                    }
                    textFormat: Text.PlainText
                    font.family: Theme.fontNumber
                    font.pixelSize: cardRoot.artistFontSize
                    color: Theme.subtext1
                    elide: Text.ElideRight
                }
            }

            RowLayout {
                spacing: 6
                Layout.alignment: Qt.AlignVCenter

                SkipButton {
                    iconText: "skip_previous"
                    actionEnabled: cardRoot.canPrev
                    onTriggered: cardRoot.player.previous()
                }

                Item {
                    Layout.preferredWidth: cardRoot.playButtonSize
                    Layout.preferredHeight: cardRoot.playButtonSize

                    MaterialShape {
                        anchors.fill: parent
                        shape: (playHover.containsMouse && cardRoot.canTogglePlay)
                            ? MaterialShape.Cookie4Sided
                            : MaterialShape.Square
                        animationDuration: 260
                        animationEasing.type: Easing.OutBack
                        color: cardRoot.canTogglePlay
                            ? (playHover.containsMouse ? Qt.lighter(Theme.blue, 1.12) : Theme.blue)
                            : Theme.surface1

                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    MaterialIcon {
                        anchors.fill: parent
                        text: (cardRoot.player && cardRoot.player.isPlaying) ? "pause" : "play_arrow"
                        fillValue: 1
                        iconSize: cardRoot.playIconSize
                        color: cardRoot.canTogglePlay ? Theme.bg : Theme.overlay1
                    }

                    MouseArea {
                        id: playHover
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: cardRoot.canTogglePlay
                        cursorShape: cardRoot.canTogglePlay ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            cardRoot.player.togglePlaying();
                            cardRoot.interactionCompleted();
                        }
                    }
                }

                SkipButton {
                    iconText: "skip_next"
                    actionEnabled: cardRoot.canNext
                    onTriggered: cardRoot.player.next()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            opacity: cardRoot.trackLength > 0 ? 1.0 : 0.35

            Behavior on opacity { NumberAnimation { duration: 150 } }

            Text {
                text: cardRoot.formatTime(cardRoot.displayPosition)
                textFormat: Text.PlainText
                font.family: Theme.fontNumber
                font.pixelSize: cardRoot.timeFontSize
                color: Theme.subtext0
                Layout.alignment: Qt.AlignVCenter
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 16
                Layout.alignment: Qt.AlignVCenter

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: (seekHover.containsMouse || cardRoot.isSeeking) ? 6 : 4
                    radius: height / 2
                    color: Qt.rgba(Theme.subtext0.r, Theme.subtext0.g, Theme.subtext0.b, 0.16)

                    Behavior on height { NumberAnimation { duration: 120 } }

                    Rectangle {
                        id: trackFill
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: {
                            if (cardRoot.trackLength <= 0) return 0;
                            var ratio = Math.max(0.0, Math.min(1.0, cardRoot.displayPosition / cardRoot.trackLength));
                            return parent.width * ratio;
                        }
                        radius: parent.radius
                        color: Theme.blue
                    }

                    Rectangle {
                        width: 10
                        height: 10
                        radius: 5
                        color: Theme.subtext0
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, trackFill.width - (width / 2)))
                        visible: (seekHover.containsMouse || cardRoot.isSeeking) && cardRoot.canSeek
                        scale: (seekHover.pressed || cardRoot.isSeeking) ? 1.2 : 1.0

                        Behavior on scale { NumberAnimation { duration: 100 } }
                    }
                }

                MouseArea {
                    id: seekHover
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: cardRoot.canSeek
                    cursorShape: cardRoot.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor

                    function seekToMouse(mouseX) {
                        if (cardRoot.trackLength <= 0) return;
                        var ratio = Math.max(0.0, Math.min(1.0, mouseX / width));
                        cardRoot.seekPosition = ratio * cardRoot.trackLength;
                    }

                    onPressed: mouse => {
                        cardRoot.isSeeking = true;
                        seekToMouse(mouse.x);
                        cardRoot.interactionCompleted();
                    }

                    onPositionChanged: mouse => {
                        if (cardRoot.isSeeking) seekToMouse(mouse.x);
                    }

                    onReleased: mouse => {
                        if (!cardRoot.isSeeking) return;
                        seekToMouse(mouse.x);
                        cardRoot.applySeek(cardRoot.seekPosition);
                        cardRoot.isSeeking = false;
                        cardRoot.interactionCompleted();
                    }

                    onCanceled: cardRoot.isSeeking = false

                    onWheel: wheel => {
                        if (!cardRoot.canSeek || !cardRoot.player) return;
                        var step = wheel.angleDelta.y > 0 ? 5.0 : -5.0;
                        cardRoot.applySeek((cardRoot.player.position ?? 0.0) + step);
                        cardRoot.interactionCompleted();
                    }
                }
            }

            Text {
                text: cardRoot.formatTime(cardRoot.trackLength)
                textFormat: Text.PlainText
                font.family: Theme.fontNumber
                font.pixelSize: cardRoot.timeFontSize
                color: Theme.subtext0
                Layout.alignment: Qt.AlignVCenter
            }
        }
    }
}
