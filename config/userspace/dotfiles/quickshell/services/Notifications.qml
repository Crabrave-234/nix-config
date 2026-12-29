pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import servicecore 1.0

Singleton {
  id: root

  property bool dndActive: false
  property var activePopups: []

  property int _uidSeq: 0
  property var _rawRefs: ({})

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
    activePopups = activePopups.filter(p => p.uid !== uid);
    Toast.syncWithPopupQueue();
  }

  function _recordEntry(entry, rawNotif, showPopup) {
    if (!showPopup || dndActive) {
      if (rawNotif) _detachRawRef(entry.uid, "expire");
      return;
    }

    var popupEntry = Object.assign({}, entry, { rawNotif: rawNotif });
    var nextPopups = activePopups.slice();
    nextPopups.unshift(popupEntry);
    while (nextPopups.length > 5) {
      var dropped = nextPopups.pop();
      if (dropped && dropped.uid) _detachRawRef(dropped.uid, "expire");
    }
    activePopups = nextPopups;
    Toast.syncWithPopupQueue();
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
      time: Qt.formatDateTime(new Date(), "HH:mm")
    }, null, true);
  }

  function dismissPopup(uid, userDismissed) {
    if (!uid) return;
    activePopups = activePopups.filter(p => p.uid !== uid);
    _detachRawRef(uid, userDismissed ? "dismiss" : "expire");
    Toast.syncWithPopupQueue();
  }

  function clearAllHistory() {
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
    bodySupported: true
    actionsSupported: true
    imageSupported: false
    bodyMarkupSupported: false
    bodyHyperlinksSupported: false
    bodyImagesSupported: false
    persistenceSupported: false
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
        time: Qt.formatDateTime(new Date(), "HH:mm")
      }, notif, !notif.lastGeneration);
    }
  }
}
