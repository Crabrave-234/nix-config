pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import servicecore 1.0

Singleton {
    id: root

    property bool dndActive: false
    property var activePopups: []
    readonly property alias historyModel: historyListModel
    readonly property int historyCount: historyListModel.count

    property int _uidSeq: 0
    property var _rawRefs: ({})

    ListModel {
        id: historyListModel
    }

    function resolveIcon(iconName) {
        return Paths.resolveIconSource(iconName, Quickshell.iconPath, Theme.homeDir);
    }

    function _sanitizeText(raw) {
        if (!raw) return "";
        var stripped = String(raw)
            .replace(/<br\s*\/?>/gi, "\n")
            .replace(/<[^>]*>/g, "");
        var entities = {
            "&amp;": "&",
            "&lt;": "<",
            "&gt;": ">",
            "&quot;": "\"",
            "&#39;": "'",
            "&#039;": "'",
            "&apos;": "'",
            "&nbsp;": " "
        };
        return stripped.replace(/&(amp|lt|gt|quot|#39|#039|apos|nbsp);/g, function(m) {
            return entities[m] || m;
        }).trim();
    }

    function _findHistoryIndex(uid) {
        for (var i = 0; i < historyListModel.count; i++) {
            if (historyListModel.get(i).uid === uid) return i;
        }
        return -1;
    }

    function _detachRawRef(uid, action) {
        var raw = _rawRefs[uid];
        if (raw) {
            delete _rawRefs[uid];
            try {
                if (action === "dismiss") raw.dismiss();
                else if (action === "expire") raw.expire();
            } catch (e) {
            }
        }
    }

    function _removeUid(uid) {
        var idx = _findHistoryIndex(uid);
        if (idx !== -1) historyListModel.remove(idx);
        activePopups = activePopups.filter(p => p.uid !== uid);
        Toast.syncWithPopupQueue();
    }

    function _recordEntry(entry, rawNotif, showPopup) {
        if (!entry.transient) {
            historyListModel.insert(0, {
                uid: entry.uid,
                appName: entry.appName,
                appIcon: entry.appIcon,
                summary: entry.summary,
                body: entry.body,
                urgency: entry.urgency,
                time: entry.time
            });
            while (historyListModel.count > 25) {
                var dropped = historyListModel.get(historyListModel.count - 1);
                var droppedUid = dropped.uid;
                historyListModel.remove(historyListModel.count - 1);
                if (!activePopups.some(p => p.uid === droppedUid)) {
                    _detachRawRef(droppedUid, "expire");
                }
            }
        }

        if (showPopup && !dndActive) {
            var popupEntry = Object.assign({}, entry, { rawNotif: rawNotif });
            delete popupEntry.transient;
            var nextPopups = activePopups.slice();
            nextPopups.unshift(popupEntry);
            activePopups = nextPopups.slice(0, 5);
            Toast.syncWithPopupQueue();
        }
    }

    function pushLocal(opts) {
        if (!opts) return;
        _uidSeq++;
        var uid = "local_" + Date.now() + "_" + _uidSeq;
        _recordEntry({
            uid: uid,
            appName: opts.appName || "System",
            appIcon: opts.appIcon || "",
            summary: opts.summary || "",
            body: opts.body || "",
            urgency: opts.urgency !== undefined ? opts.urgency : NotificationUrgency.Normal,
            time: Qt.formatDateTime(new Date(), "HH:mm"),
            transient: Boolean(opts.transient)
        }, null, true);
    }

    function dismissPopup(uid, userDismissed) {
        if (!uid) return;
        activePopups = activePopups.filter(p => p.uid !== uid);
        if (userDismissed) {
            _detachRawRef(uid, "dismiss");
        } else if (_findHistoryIndex(uid) === -1) {
            _detachRawRef(uid, "expire");
        }
        Toast.syncWithPopupQueue();
    }

    function removeHistoryItem(uid) {
        if (!uid) return;
        _removeUid(uid);
        _detachRawRef(uid, "dismiss");
    }

    function clearAllHistory() {
        historyListModel.clear();
        activePopups = [];
        for (const uid of Object.keys(_rawRefs)) {
            _detachRawRef(uid, "dismiss");
        }
        Toast.syncWithPopupQueue();
    }

    function toggleDnd() {
        dndActive = !dndActive;
    }

    NotificationServer {
        id: server
        bodySupported: true
        actionsSupported: true
        imageSupported: false
        bodyMarkupSupported: false
        bodyHyperlinksSupported: false
        bodyImagesSupported: false
        persistenceSupported: true
        keepOnReload: true

        onNotification: notif => {
            if (!notif) return;
            notif.tracked = true;

            root._uidSeq++;
            var uid = "notif_" + notif.id + "_" + root._uidSeq;
            root._rawRefs[uid] = notif;

            notif.closed.connect(reason => {
                delete root._rawRefs[uid];
                if (reason === NotificationCloseReason.CloseRequested) {
                    root._removeUid(uid);
                }
            });

            root._recordEntry({
                uid: uid,
                appName: notif.appName || "System",
                appIcon: notif.appIcon || "",
                summary: root._sanitizeText(notif.summary),
                body: root._sanitizeText(notif.body),
                urgency: notif.urgency,
                time: Qt.formatDateTime(new Date(), "HH:mm"),
                transient: Boolean(notif.transient)
            }, notif, !notif.lastGeneration);
        }
    }
}
