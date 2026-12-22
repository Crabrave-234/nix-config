pragma Singleton

import QtQuick
import Quickshell
import servicecore 1.0

Singleton {
    id: root

    property bool osdActive: false
    property bool osdVisible: false
    property string osdMode: "volume"
    readonly property int brightnessPct: PowerBackend.brightnessPct

    property bool _initialized: false
    property bool _suppressSinkOsd: false

    function triggerOsd(mode) {
        retractTimer.stop();
        osdVisible = true;
        osdMode = mode;
        osdActive = true;
        hideTimer.restart();
    }

    function holdOsd() {
        hideTimer.stop();
    }

    function resumeOsd() {
        hideTimer.restart();
    }

    Connections {
        target: Audio

        function onDefaultSinkChanged() {
            root._suppressSinkOsd = true;
            sinkGuardTimer.restart();
        }

        function onDefaultSourceChanged() {
            root._suppressSinkOsd = true;
            sinkGuardTimer.restart();
        }

        function onVolumeChanged() {
            if (root._initialized && !root._suppressSinkOsd) {
                root.triggerOsd("volume");
            }
        }

        function onMutedChanged() {
            if (root._initialized && !root._suppressSinkOsd) {
                root.triggerOsd("volume");
            }
        }

        function onMicMutedChanged() {
            if (root._initialized && !root._suppressSinkOsd) {
                root.triggerOsd("mic");
            }
        }
    }

    Connections {
        target: PowerBackend
        function onBrightnessPctChanged() {
            if (root._initialized) {
                root.triggerOsd("brightness");
            }
        }
    }

    Timer {
        id: initTimer
        interval: 800
        running: Audio.ready
        repeat: false
        onTriggered: root._initialized = true
    }

    Timer {
        id: sinkGuardTimer
        interval: 200
        repeat: false
        onTriggered: root._suppressSinkOsd = false
    }

    Timer {
        id: hideTimer
        interval: 1800
        repeat: false
        onTriggered: {
            root.osdActive = false;
            retractTimer.restart();
        }
    }

    Timer {
        id: retractTimer
        interval: 260
        repeat: false
        onTriggered: {
            if (!root.osdActive) root.osdVisible = false;
        }
    }
}
