pragma Singleton

import QtQuick
import Quickshell
import servicecore 1.0

Singleton {
    id: root

    property bool launcherOpen: false
    property bool locked: false

    function openLauncher() {
        launcherOpen = true;
        NetworkBackend.refresh();
    }

    function closeLauncher() {
        launcherOpen = false;
    }

    function toggleLauncher() {
        if (launcherOpen) closeLauncher();
        else openLauncher();
    }

    function lock() {
        launcherOpen = false;
        locked = true;
    }

    function unlock() {
        locked = false;
    }

    readonly property alias stopwatch: stopwatchObj

    QtObject {
        id: stopwatchObj

        property bool running: false
        property int seconds: 0

        readonly property string formatted: {
            const h = Math.floor(seconds / 3600);
            const m = Math.floor((seconds % 3600) / 60);
            const s = seconds % 60;
            const mStr = (m < 10 ? "0" : "") + m;
            const sStr = (s < 10 ? "0" : "") + s;
            if (h > 0) {
                return (h < 10 ? "0" : "") + h + ":" + mStr + ":" + sStr;
            }
            return mStr + ":" + sStr;
        }

        function toggle() {
            running = !running;
        }

        function reset() {
            running = false;
            seconds = 0;
        }
    }

    Timer {
        interval: 1000
        running: stopwatchObj.running
        repeat: true
        onTriggered: stopwatchObj.seconds++
    }
}
