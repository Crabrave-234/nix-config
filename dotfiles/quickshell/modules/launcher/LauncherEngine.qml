import QtQuick
import Quickshell
import qs.services
import servicecore 1.0

Item {
    id: engine

    visible: false
    width: 0
    height: 0

    property string query: ""
    property int currentIndex: -1
    property bool _isDefaultHomeState: false

    signal clearSelection()
    signal selectIndex(int idx)
    signal resetSelection()

    readonly property var clipboardItems: LauncherSearchBackend.clipboardItems
    readonly property bool _cliphistLoadedThisSession: LauncherSearchBackend.clipboardLoaded

    readonly property var fileSearchItems: LauncherSearchBackend.fileSearchItems
    readonly property bool fileSearchBusy: LauncherSearchBackend.fileSearchBusy
    property string pendingFileQuery: ""

    property var currentSearchState: ({
        icon: "search",
        iconColorKey: "blue",
        badge: "APPS",
        results: Apps.defaultApps || []
    })

    function _resolveEmojiItems(q) {
        var trimmed = (q || "").trim().toLowerCase();
        if (trimmed === "emoji") return LauncherSearchBackend.searchEmojis("emoji ", "EMOJI");
        if (trimmed.startsWith("::") || trimmed.startsWith("emoji ")) {
            return LauncherSearchBackend.searchEmojis(q, "EMOJI");
        }
        return undefined;
    }

    Timer {
        id: fileSearchDebounceTimer
        interval: 150
        repeat: false
        onTriggered: LauncherSearchBackend.startFileSearch(engine.pendingFileQuery, Theme.homeDir)
    }

    Timer {
        id: searchDebounceTimer
        interval: 35
        repeat: false
        onTriggered: engine.updateSearchResults(false)
    }

    function clearFileSearch() {
        fileSearchDebounceTimer.stop();
        pendingFileQuery = "";
        LauncherSearchBackend.clearFileSearch();
    }

    function searchFilesAsync(q) {
        if (!q || q.length < 2) {
            clearFileSearch();
            return;
        }
        if (pendingFileQuery === q) return;
        pendingFileQuery = q;
        fileSearchDebounceTimer.restart();
    }

    function updateSearchResults(preserveSelection) {
        searchDebounceTimer.stop();
        var prevIdx = engine.currentIndex;
        var prevList = currentSearchState ? currentSearchState.results : [];
        var prevItem = (preserveSelection && prevIdx >= 0 && prevIdx < prevList.length) ? prevList[prevIdx] : null;

        currentSearchState = LauncherRouter.routeQuery(engine.query, {
            indexedApps: Apps.indexedApps,
            defaultApps: ShellState.launcherOpen ? Apps.ensureDefaultApps() : [],
            clipboardItems: clipboardItems,
            clipboardLoaded: _cliphistLoadedThisSession,
            fileSearchItems: fileSearchItems,
            fileSearchBusy: fileSearchBusy,
            emojiItems: engine._resolveEmojiItems(engine.query)
        });
        _isDefaultHomeState = (engine.query.trim().length === 0);

        var nextList = currentSearchState.results || [];
        if (nextList.length === 0) {
            engine.clearSelection();
            return;
        }

        if (prevItem) {
            var matchedIdx = -1;
            for (var i = 0; i < nextList.length; i++) {
                if (nextList[i].type === prevItem.type && nextList[i].title === prevItem.title) {
                    matchedIdx = i;
                    break;
                }
            }
            if (matchedIdx !== -1) {
                engine.selectIndex(matchedIdx);
                return;
            }
        }
        engine.resetSelection();
    }

    function onQueryInput(text) {
        query = text;
        var q = text.trim();
        var qLower = q.toLowerCase();
        if (qLower.startsWith("f ") || q.startsWith("@")) {
            var fileQ = q.startsWith("@") ? q.substring(1).trim() : q.substring(2).trim();
            searchFilesAsync(fileQ);
        } else {
            clearFileSearch();
        }
        if ((qLower === "cb" || qLower === "clip" || qLower.startsWith("cb ") || qLower.startsWith("clip "))
                && !_cliphistLoadedThisSession) {
            LauncherSearchBackend.loadClipboard();
        }
        if (!q || q.startsWith(">") || q.startsWith(":")) {
            updateSearchResults(false);
        } else {
            searchDebounceTimer.restart();
        }
    }

    Component.onDestruction: {
        searchDebounceTimer.stop();
        fileSearchDebounceTimer.stop();
        LauncherSearchBackend.clearFileSearch();
        LauncherSearchBackend.clearClipboard();
    }

    function beginSession() {
        LauncherSearchBackend.clearClipboard();
        query = "";
        clearFileSearch();
        if (_isDefaultHomeState && currentSearchState && currentSearchState.results && currentSearchState.results.length > 0) {
            engine.resetSelection();
        } else {
            updateSearchResults(false);
        }
    }

    function clearSession() {
        searchDebounceTimer.stop();
        clearFileSearch();
        LauncherSearchBackend.clearClipboard();
        query = "";
        _isDefaultHomeState = false;
        currentSearchState = ({
            icon: "search",
            iconColorKey: "blue",
            badge: "APPS",
            results: []
        });
        Apps.releaseDefaultApps();
    }

    function copyTextSafely(text, label) {
        var val = String(text ?? "");
        Quickshell.execDetached(["wl-copy", "--", val]);
        Notifications.pushLocal({
            appName: "Launcher",
            appIcon: "edit-copy",
            summary: label || "Copied to Clipboard",
            body: val
        });
    }

    function executeItem(item) {
        if (!item || item.type === "info") return;

        if (item.type === "calc" || item.type === "copy") {
            copyTextSafely(item.result !== undefined ? item.result : item.text, item.badge);
        } else if (item.type === "clipboard") {
            Quickshell.execDetached([
                "sh", "-c",
                "cliphist decode \"$1\" | wl-copy",
                "sh", String(item.id)
            ]);
            Notifications.pushLocal({
                appName: "Launcher",
                appIcon: "edit-copy",
                summary: "Copied from Clipboard",
                body: "Clip #" + String(item.id) + " copied"
            });
        } else if (item.type === "file") {
            Quickshell.execDetached(["xdg-open", item.path]);
        } else if (item.type === "action") {
            if (item.serviceAction === "lock") {
                ShellState.lock();
                return;
            } else if (item.serviceAction === "suspend") {
                if (!Power.suspend(true)) {
                    Toast.showSystemToast("caffeine", "enabled", "Suspend blocked by Caffeine", "Caffeine Enabled", -1, "coffee");
                }
            } else if (item.serviceAction === "reboot") {
                Power.reboot();
            } else if (item.serviceAction === "poweroff") {
                Power.poweroff();
            } else if (item.serviceAction === "toggleMute") {
                Audio.toggleMute();
            } else if (item.serviceAction === "cycleAudioSink") {
                Audio.cycleSink();
            } else if (item.serviceAction === "cycleMediaSource") {
                Media.cycleSource();
            } else if (item.serviceAction === "nextWallpaper") {
                Theme.nextWallpaper();
            } else if (item.serviceAction === "exit") {
                Hypr.exit();
            } else if (item.argv && item.argv.length > 0) {
                Quickshell.execDetached(item.argv);
            }
        } else if (item.type === "cmd") {
            Quickshell.execDetached([
                Theme.configDir + "/kitty/spawn_kitty.sh",
                "sh", "-c", item.cmd
            ]);
        } else if (item.type === "app" && item.app) {
            item.app.execute();
        }

        ShellState.closeLauncher();
    }

    onFileSearchItemsChanged: {
        var q = query.trim();
        var qLower = q.toLowerCase();
        if (qLower.startsWith("f ") || q.startsWith("@")) {
            updateSearchResults(true);
        }
    }

    onFileSearchBusyChanged: {
        var q = query.trim();
        var qLower = q.toLowerCase();
        if (qLower.startsWith("f ") || qLower === "f" || q.startsWith("@")) {
            updateSearchResults(true);
        }
    }

    onClipboardItemsChanged: {
        var qLower = query.trim().toLowerCase();
        if (qLower === "cb" || qLower === "clip" || qLower.startsWith("cb ") || qLower.startsWith("clip ")) {
            updateSearchResults(true);
        }
    }

    Connections {
        target: Apps
        function onDefaultAppsChanged() {
            engine._isDefaultHomeState = false;
            if (ShellState.launcherOpen && !engine.query.trim()) engine.updateSearchResults(false);
        }
    }
}
