#include "niri_ipc_backend.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>

#include <algorithm>

NiriIpcBackend::NiriIpcBackend(QObject *parent)
    : QObject(parent), m_socketPath(QString::fromLocal8Bit(qgetenv("NIRI_SOCKET"))) {
    m_debounceTimer.setSingleShot(true);
    m_debounceTimer.setInterval(40);
    connect(&m_debounceTimer, &QTimer::timeout, this, &NiriIpcBackend::refresh);

    m_reconnectTimer.setSingleShot(true);
    m_reconnectTimer.setInterval(1000);
    connect(&m_reconnectTimer, &QTimer::timeout, this, [this]() {
        if (m_eventStreamEnabled) connectEventStream();
    });

    connect(&m_eventSocket, &QLocalSocket::readyRead, this, &NiriIpcBackend::onEventData);
    connect(&m_eventSocket, &QLocalSocket::connected, this, [this]() {
        m_reconnectTimer.stop();
        m_eventBuffer.clear();
        m_needsOverviewSync = true;
        m_eventSocket.write("\"EventStream\"\n");
        m_eventSocket.flush();
    });
    connect(&m_eventSocket, &QLocalSocket::disconnected, this, [this]() {
        if (m_eventStreamEnabled) m_reconnectTimer.start();
    });
}

void NiriIpcBackend::startEventStream() {
    if (m_eventStreamEnabled) return;
    m_eventStreamEnabled = true;
    if (!m_socketPath.isEmpty()) {
        refresh();
        connectEventStream();
    }
}

void NiriIpcBackend::connectEventStream() {
    if (m_socketPath.isEmpty()) return;
    if (m_eventSocket.state() == QLocalSocket::ConnectedState ||
        m_eventSocket.state() == QLocalSocket::ConnectingState) {
        return;
    }
    m_eventSocket.connectToServer(m_socketPath);
}

void NiriIpcBackend::onEventData() {
    m_eventBuffer.append(m_eventSocket.readAll());
    qsizetype start = 0;
    qsizetype nl;
    bool shouldRefresh = false;
    bool overviewChanged = false;
    while ((nl = m_eventBuffer.indexOf('\n', start)) >= 0) {
        const qsizetype lineStart = start;
        const qsizetype lineLen = nl - lineStart;
        const QByteArrayView line(m_eventBuffer.constData() + lineStart, lineLen);
        start = nl + 1;
        if (line.contains("OverviewOpenedOrClosed")) {
            const QJsonDocument doc = QJsonDocument::fromJson(
                QByteArray::fromRawData(m_eventBuffer.constData() + lineStart, lineLen)
            );
            if (doc.isObject()) {
                const QJsonObject ev =
                    doc.object().value(QStringLiteral("OverviewOpenedOrClosed")).toObject();
                const bool isOpen = ev.value(QStringLiteral("is_open")).toBool();
                m_needsOverviewSync = false;
                if (isOpen != m_overviewOpen) {
                    m_overviewOpen = isOpen;
                    overviewChanged = true;
                }
            }
        } else if (line.contains("Workspace") || line.contains("Window") || line.contains("Output")) {
            shouldRefresh = true;
        }
    }
    if (start > 0) {
        m_eventBuffer.remove(0, start);
    }
    if (overviewChanged) {
        emit stateChanged();
    }
    if (shouldRefresh) {
        m_debounceTimer.start();
    }
}

QJsonObject NiriIpcBackend::sendRequest(const QByteArray &requestLine) const {
    if (m_socketPath.isEmpty()) return {};

    if (m_cmdSocket.state() != QLocalSocket::ConnectedState) {
        m_cmdSocket.abort();
        m_cmdSocket.connectToServer(m_socketPath);
        if (!m_cmdSocket.waitForConnected(150)) return {};
    }

    if (m_cmdSocket.write(requestLine) != requestLine.size() || !m_cmdSocket.flush()) {
        m_cmdSocket.abort();
        m_cmdSocket.connectToServer(m_socketPath);
        if (!m_cmdSocket.waitForConnected(150)) return {};
        m_cmdSocket.write(requestLine);
        m_cmdSocket.flush();
    }

    QByteArray buf;
    while (buf.indexOf('\n') < 0) {
        if (!m_cmdSocket.waitForReadyRead(150)) {
            m_cmdSocket.abort();
            return {};
        }
        buf.append(m_cmdSocket.readAll());
    }

    const int nl = buf.indexOf('\n');
    const QByteArray line = (nl >= 0) ? buf.left(nl) : buf;
    const QJsonDocument doc = QJsonDocument::fromJson(line);
    if (!doc.isObject()) return {};
    return doc.object().value(QStringLiteral("Ok")).toObject();
}

void NiriIpcBackend::sendAction(const QByteArray &requestLine) const {
    (void)sendRequest(requestLine);
}

void NiriIpcBackend::refresh() {
    const QJsonObject wsReply = sendRequest("\"Workspaces\"\n");
    if (wsReply.contains(QStringLiteral("Workspaces"))) {
        const QJsonArray arr = wsReply.value(QStringLiteral("Workspaces")).toArray();
        QVariantList list;
        list.reserve(arr.size());
        QVariantMap focused;
        for (const QJsonValue &v : arr) {
            if (!v.isObject()) continue;
            const QVariantMap map = v.toObject().toVariantMap();
            list.append(map);
            if (map.value(QStringLiteral("is_focused")).toBool()) {
                focused = map;
            }
        }
        std::sort(list.begin(), list.end(), [](const QVariant &a, const QVariant &b) {
            return a.toMap().value(QStringLiteral("idx")).toInt() <
                   b.toMap().value(QStringLiteral("idx")).toInt();
        });
        m_workspaces = list;
        m_focusedWorkspace = focused;
    }

    const QJsonObject outReply = sendRequest("\"FocusedOutput\"\n");
    if (outReply.contains(QStringLiteral("FocusedOutput"))) {
        const QJsonObject outObj = outReply.value(QStringLiteral("FocusedOutput")).toObject();
        const QString name = outObj.value(QStringLiteral("name")).toString();
        if (!name.isEmpty()) {
            m_focusedOutputName = name;
        }
    }

    const QJsonObject winReply = sendRequest("\"FocusedWindow\"\n");
    if (winReply.contains(QStringLiteral("FocusedWindow"))) {
        const QJsonValue val = winReply.value(QStringLiteral("FocusedWindow"));
        if (val.isObject()) {
            m_activeToplevel = val.toObject().toVariantMap();
        } else {
            m_activeToplevel.clear();
            // When an exclusive-focus layer-shell surface (such as the launcher)
            // is open, niri returns null for FocusedWindow while preserving the
            // highlighted window in the focused workspace's active_window_id.
            bool hasActiveWindowId = false;
            const qint64 activeWindowId =
                m_focusedWorkspace.value(QStringLiteral("active_window_id"))
                    .toLongLong(&hasActiveWindowId);
            if (hasActiveWindowId) {
                const QJsonObject windowsReply = sendRequest("\"Windows\"\n");
                if (windowsReply.contains(QStringLiteral("Windows"))) {
                    const QJsonArray windows =
                        windowsReply.value(QStringLiteral("Windows")).toArray();
                    for (const QJsonValue &w : windows) {
                        if (!w.isObject()) continue;
                        const QJsonObject wObj = w.toObject();
                        const QJsonValue idVal = wObj.value(QStringLiteral("id"));
                        if (idVal.isDouble() && idVal.toInteger() == activeWindowId) {
                            m_activeToplevel = wObj.toVariantMap();
                            break;
                        }
                    }
                }
            }
        }
    }

    if (m_needsOverviewSync) {
        const QJsonObject overviewReply = sendRequest("\"OverviewState\"\n");
        if (overviewReply.contains(QStringLiteral("OverviewState"))) {
            const QJsonObject ovObj = overviewReply.value(QStringLiteral("OverviewState")).toObject();
            m_overviewOpen = ovObj.value(QStringLiteral("is_open")).toBool();
            m_needsOverviewSync = false;
        }
    }

    m_stateTick += 1;
    emit stateChanged();
}

void NiriIpcBackend::focusWorkspace(int idx) const {
    if (idx <= 0) return;
    const QByteArray req =
        "{\"Action\":{\"FocusWorkspace\":{\"reference\":{\"Index\":" +
        QByteArray::number(idx) + "}}}}\n";
    sendAction(req);
}

void NiriIpcBackend::quit() const {
    sendAction("{\"Action\":{\"Quit\":{\"skip_confirmation\":true}}}\n");
}
