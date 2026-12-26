#include "niri_ipc_backend.h"

#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcessEnvironment>

#include <algorithm>

NiriIpcBackend::NiriIpcBackend(QObject *parent) : QObject(parent) {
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
    if (!socketPath().isEmpty()) {
        refresh();
        connectEventStream();
    }
}

QString NiriIpcBackend::socketPath() const {
    return QProcessEnvironment::systemEnvironment().value(QStringLiteral("NIRI_SOCKET"));
}

void NiriIpcBackend::connectEventStream() {
    const QString path = socketPath();
    if (path.isEmpty()) return;
    if (m_eventSocket.state() == QLocalSocket::ConnectedState ||
        m_eventSocket.state() == QLocalSocket::ConnectingState) {
        return;
    }
    m_eventSocket.connectToServer(path);
}

void NiriIpcBackend::onEventData() {
    m_eventBuffer.append(m_eventSocket.readAll());
    int nl;
    bool shouldRefresh = false;
    while ((nl = m_eventBuffer.indexOf('\n')) >= 0) {
        const QByteArray line = m_eventBuffer.left(nl);
        m_eventBuffer.remove(0, nl + 1);
        if (line.contains("Workspace") || line.contains("Window") || line.contains("Output")) {
            shouldRefresh = true;
        }
    }
    if (shouldRefresh) {
        m_debounceTimer.start();
    }
}

QJsonObject NiriIpcBackend::sendRequest(const QByteArray &requestLine) const {
    const QString path = socketPath();
    if (path.isEmpty()) return {};

    QLocalSocket sock;
    sock.connectToServer(path);
    if (!sock.waitForConnected(150)) return {};

    sock.write(requestLine);
    sock.flush();

    QByteArray buf;
    while (buf.indexOf('\n') < 0) {
        if (!sock.waitForReadyRead(150)) break;
        buf.append(sock.readAll());
    }
    sock.disconnectFromServer();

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
            const QJsonObject winObj = val.toObject();
            m_activeToplevel = winObj.toVariantMap();
            m_focusedWindowLayout = winObj.value(QStringLiteral("layout")).toObject().toVariantMap();
        } else {
            m_activeToplevel.clear();
            m_focusedWindowLayout.clear();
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

int NiriIpcBackend::queryCapsLockState() const {
    QDir leds(QStringLiteral("/sys/class/leds"));
    const QStringList entries = leds.entryList(QStringList() << QStringLiteral("*capslock*"), QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QString &entry : entries) {
        QFile f(leds.absoluteFilePath(entry + QStringLiteral("/brightness")));
        if (f.open(QIODevice::ReadOnly)) {
            const QByteArray val = f.readAll().trimmed();
            if (!val.isEmpty()) {
                return (val != "0") ? 1 : 0;
            }
        }
    }
    return -1;
}
