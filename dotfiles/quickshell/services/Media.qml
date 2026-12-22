pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root

    property string preferredDbusName: ""

    readonly property var availablePlayers: (Mpris.players?.values ?? [])
        .filter(p => p && p.dbusName !== "org.mpris.MediaPlayer2.playerctld")

    readonly property MprisPlayer activePlayer: {
        const players = availablePlayers;
        if (!players.length) return null;
        return players.find(p => preferredDbusName && p.dbusName === preferredDbusName)
            ?? players.find(p => p.isPlaying)
            ?? players.find(p => (p.trackTitle?.length ?? 0) > 0)
            ?? players[0];
    }

    readonly property bool hasActiveMedia: Boolean(activePlayer?.trackTitle?.length)

    onAvailablePlayersChanged: {
        if (preferredDbusName && !availablePlayers.some(p => p.dbusName === preferredDbusName)) {
            preferredDbusName = "";
        }
    }

    function cycleSource() {
        const players = availablePlayers;
        if (players.length <= 1) return;

        const nextPlayer = players[(players.indexOf(activePlayer) + 1) % players.length];
        if (!nextPlayer) return;

        preferredDbusName = nextPlayer.dbusName;
        const name = nextPlayer.identity || "Media Player";
        const title = nextPlayer.trackTitle || "";
        const label = title.length > 0 ? (name + ": " + title) : name;
        Toast.showSystemToast("media", "connected", label, "Media Source", -1, "audio-x-generic");
    }

    function playPause() {
        const p = activePlayer;
        if (p && p.canTogglePlaying) p.togglePlaying();
    }

    function next() {
        const p = activePlayer;
        if (p && p.canGoNext) p.next();
    }

    function previous() {
        const p = activePlayer;
        if (p && p.canGoPrevious) p.previous();
    }
}
