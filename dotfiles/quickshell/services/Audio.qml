pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property PwNode defaultSink: Pipewire.defaultAudioSink
    readonly property PwNode defaultSource: Pipewire.defaultAudioSource
    readonly property bool ready: Pipewire.ready

    readonly property real volume: defaultSink?.audio?.volume ?? 0.0
    readonly property bool muted: defaultSink?.audio?.muted ?? false
    readonly property bool micMuted: defaultSource?.audio?.muted ?? false

    property list<PwNode> sinks: []

    function refreshSinks() {
        var nodes = Pipewire.nodes?.values ?? [];
        var list = [];
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i];
            if (!n || n.isStream || !n.isSink) continue;
            if ((n.name || "").toLowerCase().indexOf("jamesdsp") !== -1) continue;
            list.push(n);
        }
        list.sort((a, b) => a.id - b.id);
        root.sinks = list;
    }

    Connections {
        target: Pipewire.nodes
        function onValuesChanged() {
            root.refreshSinks();
        }
    }

    Component.onCompleted: refreshSinks()

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource, ...root.sinks].filter(Boolean)
    }

    function toggleMute() {
        if (defaultSink?.audio) {
            defaultSink.audio.muted = !defaultSink.audio.muted;
        }
    }

    function adjustVolume(delta) {
        if (defaultSink?.audio) {
            defaultSink.audio.volume = Math.max(0.0, Math.min(1.0, defaultSink.audio.volume + delta));
        }
    }

    function cycleSink() {
        refreshSinks();
        if (sinks.length === 0) return;

        var curId = defaultSink ? defaultSink.id : -1;
        var nextSink = sinks[0];
        for (var k = 0; k < sinks.length; k++) {
            if (sinks[k].id === curId) {
                nextSink = sinks[(k + 1) % sinks.length];
                break;
            }
        }

        Pipewire.preferredDefaultAudioSink = nextSink;
        var desc = nextSink.description || nextSink.nickname || nextSink.name || "Audio Output";
        Toast.showSystemToast("audio", "connected", desc, "Current Audio Output", -1, "media_output");
    }
}
