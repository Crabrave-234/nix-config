#include "hypr_ipc_backend.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalSocket>
#include <QProcessEnvironment>

int HyprIpcBackend::queryCapsLockState() const {
    const QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    const QString sig = env.value(QStringLiteral("HYPRLAND_INSTANCE_SIGNATURE"));
    const QString xdg = env.value(QStringLiteral("XDG_RUNTIME_DIR"));
    if (sig.isEmpty() || xdg.isEmpty()) return -1;

    const QString sockPath = xdg + QStringLiteral("/hypr/") + sig + QStringLiteral("/.socket.sock");
    QLocalSocket sock;
    sock.connectToServer(sockPath);
    if (!sock.waitForConnected(200)) return -1;

    sock.write("j/devices");
    sock.flush();
    if (!sock.waitForReadyRead(200)) return -1;

    QByteArray payload = sock.readAll();
    while (sock.waitForReadyRead(30)) {
        payload.append(sock.readAll());
    }
    sock.disconnectFromServer();

    const QJsonDocument doc = QJsonDocument::fromJson(payload);
    if (!doc.isObject()) return -1;

    const QJsonArray kbs = doc.object().value(QStringLiteral("keyboards")).toArray();
    if (kbs.isEmpty()) return -1;

    QJsonObject mainKb = kbs.at(0).toObject();
    for (const QJsonValue &v : kbs) {
        const QJsonObject obj = v.toObject();
        if (obj.value(QStringLiteral("main")).toBool()) {
            mainKb = obj;
            break;
        }
    }

    const QJsonValue caps = mainKb.value(QStringLiteral("capsLock"));
    return caps.isBool() ? (caps.toBool() ? 1 : 0) : -1;
}
