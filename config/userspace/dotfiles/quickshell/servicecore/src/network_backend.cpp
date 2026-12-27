#include "network_backend.h"
#include "sysfs_utils.h"

#include <QDateTime>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusPendingCall>
#include <QDBusPendingCallWatcher>
#include <QDBusReply>
#include <QDBusVariant>
#include <QMap>
#include <QMetaObject>
#include <QPointer>
#include <QThread>
#include <QTimer>
#include <filesystem>

namespace fs = std::filesystem;
using namespace qs::sysfs;

namespace qs::net {
using InterfaceMap = QMap<QString, QVariantMap>;
using ManagedObjectMap = QMap<QDBusObjectPath, InterfaceMap>;
} // namespace qs::net

Q_DECLARE_METATYPE(qs::net::InterfaceMap)
Q_DECLARE_METATYPE(qs::net::ManagedObjectMap)

namespace {
bool isUsbInterfaceName(const std::string &iface) {
    if (iface.rfind("usb", 0) == 0 || iface.rfind("rndis", 0) == 0 || iface.rfind("enx", 0) == 0) {
        return true;
    }
    if (iface.rfind("enp", 0) == 0 && iface.find('u') != std::string::npos) {
        return true;
    }
    return false;
}
} // namespace

NetworkBackend::NetworkBackend(QObject *parent) : QObject(parent) {
    qDBusRegisterMetaType<qs::net::InterfaceMap>();
    qDBusRegisterMetaType<qs::net::ManagedObjectMap>();
    refresh();
}

void NetworkBackend::setState(const QString &type, const QString &label, bool powered) {
    if (m_netType == type && m_netLabel == label && m_netPowered == powered) return;
    m_netType = type;
    m_netLabel = label;
    m_netPowered = powered;
    emit stateChanged();
}

bool NetworkBackend::detectWired(QString &outType, QString &outLabel) const {
    std::string defIface;
    if (FdHandle fd = openReadOnly("/proc/net/route")) {
        char buf[4096];
        const std::string_view sv = readFd(fd.get(), buf);
        size_t pos = sv.find('\n');
        if (pos != std::string_view::npos) ++pos;
        while (pos != std::string_view::npos && pos < sv.size()) {
            const size_t nl = sv.find('\n', pos);
            const std::string_view line = (nl == std::string_view::npos) ? sv.substr(pos) : sv.substr(pos, nl - pos);
            const size_t t1 = line.find_first_of(" \t");
            if (t1 != std::string_view::npos) {
                const size_t dStart = line.find_first_not_of(" \t", t1);
                if (dStart != std::string_view::npos) {
                    const size_t dEnd = line.find_first_of(" \t", dStart);
                    const std::string_view dest = (dEnd == std::string_view::npos)
                        ? line.substr(dStart)
                        : line.substr(dStart, dEnd - dStart);
                    if (dest == "00000000") {
                        defIface = std::string(line.substr(0, t1));
                        break;
                    }
                }
            }
            if (nl == std::string_view::npos) break;
            pos = nl + 1;
        }
    }

    std::error_code ec;
    bool found = false;
    for (const auto &entry : fs::directory_iterator("/sys/class/net", ec)) {
        if (ec) break;
        const std::string iface = entry.path().filename().string();
        if (iface == "lo") continue;
        const std::string dir = entry.path().string();
        const std::string carrier = readFileSmall(dir + "/carrier");
        const std::string operstate = readFileSmall(dir + "/operstate");
        if (carrier != "1" && operstate != "up") continue;

        if (!fs::exists(dir + "/device", ec)) continue;
        if (fs::is_directory(dir + "/wireless", ec) || fs::is_directory(dir + "/phy80211", ec)) continue;

        std::string devPath;
        if (const auto canon = fs::canonical(dir + "/device", ec); !ec) {
            devPath = canon.string();
        }
        ec.clear();
        const bool isUsb = isUsbInterfaceName(iface) || devPath.find("usb") != std::string::npos;

        QString type;
        QString label;
        if (isUsb) {
            type = QStringLiteral("usb");
            std::string mfg = readFileSmall(dir + "/device/../manufacturer");
            if (mfg.empty()) mfg = readFileSmall(dir + "/device/../../manufacturer");
            std::string prod = readFileSmall(dir + "/device/../product");
            if (prod.empty()) prod = readFileSmall(dir + "/device/../../product");
            if (!mfg.empty() && mfg != "Generic") {
                label = QStringLiteral("USB (") + QString::fromStdString(mfg) + QStringLiteral(")");
            } else if (!prod.empty()) {
                label = QStringLiteral("USB (") + QString::fromStdString(prod) + QStringLiteral(")");
            } else {
                label = QStringLiteral("USB Tethering");
            }
        } else {
            type = QStringLiteral("ethernet");
            label = QStringLiteral("Ethernet");
        }

        if (iface == defIface) {
            outType = type;
            outLabel = label;
            return true;
        }
        if (!found) {
            outType = type;
            outLabel = label;
            found = true;
        }
    }
    return found;
}

void NetworkBackend::refreshIwdAsync() {
    if (m_refreshInFlight) return;
    m_refreshInFlight = true;

    QDBusMessage call = QDBusMessage::createMethodCall(
        QStringLiteral("net.connman.iwd"),
        QStringLiteral("/"),
        QStringLiteral("org.freedesktop.DBus.ObjectManager"),
        QStringLiteral("GetManagedObjects")
    );
    QDBusPendingCall pending = QDBusConnection::systemBus().asyncCall(call, 500);
    auto *watcher = new QDBusPendingCallWatcher(pending, this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        m_refreshInFlight = false;
        const QDBusMessage reply = w->reply();
        w->deleteLater();

        if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty()) {
            setState(QStringLiteral("wifi"), QStringLiteral("Disconnected"), true);
            return;
        }

        const QDBusArgument arg = reply.arguments().at(0).value<QDBusArgument>();
        qs::net::ManagedObjectMap objs;
        arg >> objs;

        bool anyAdapter = false;
        bool powered = false;
        QString connectedNetPath;
        QMap<QString, QString> networkNames;

        for (auto it = objs.constBegin(); it != objs.constEnd(); ++it) {
            const qs::net::InterfaceMap &ifaces = it.value();
            if (ifaces.contains(QStringLiteral("net.connman.iwd.Adapter"))) {
                anyAdapter = true;
                if (ifaces.value(QStringLiteral("net.connman.iwd.Adapter")).value(QStringLiteral("Powered")).toBool()) {
                    powered = true;
                }
            }
            if (ifaces.contains(QStringLiteral("net.connman.iwd.Station"))) {
                const auto &st = ifaces.value(QStringLiteral("net.connman.iwd.Station"));
                if (st.value(QStringLiteral("State")).toString() == QStringLiteral("connected")) {
                    const QDBusObjectPath netObj = st.value(QStringLiteral("ConnectedNetwork")).value<QDBusObjectPath>();
                    if (!netObj.path().isEmpty()) connectedNetPath = netObj.path();
                }
            }
            if (ifaces.contains(QStringLiteral("net.connman.iwd.Network"))) {
                const QString name = ifaces.value(QStringLiteral("net.connman.iwd.Network")).value(QStringLiteral("Name")).toString();
                if (!name.isEmpty()) networkNames.insert(it.key().path(), name);
            }
        }

        if (anyAdapter && !powered) {
            setState(QStringLiteral("none"), QStringLiteral("Wi-Fi Disabled"), false);
        } else if (!connectedNetPath.isEmpty() && networkNames.contains(connectedNetPath)) {
            setState(QStringLiteral("wifi"), networkNames.value(connectedNetPath), true);
        } else {
            setState(QStringLiteral("wifi"), QStringLiteral("Disconnected"), true);
        }
    });
}

void NetworkBackend::refresh() {
    const qint64 nowMs = QDateTime::currentMSecsSinceEpoch();
    if (m_lastWiredCheckMs > 0 && (nowMs - m_lastWiredCheckMs) < 2000 && m_lastWiredFound) {
        setState(m_lastWiredType, m_lastWiredLabel, true);
        return;
    }

    if (m_wiredCheckInFlight) return;
    m_wiredCheckInFlight = true;

    QPointer<NetworkBackend> self(this);
    QThread *worker = QThread::create([self, nowMs]() {
        if (!self) return;
        QString type;
        QString label;
        const bool found = self->detectWired(type, label);
        QMetaObject::invokeMethod(self.data(), [self, nowMs, found, type, label]() {
            if (!self) return;
            self->m_wiredCheckInFlight = false;
            self->m_lastWiredCheckMs = nowMs;
            self->m_lastWiredFound = found;
            self->m_lastWiredType = type;
            self->m_lastWiredLabel = label;
            if (found) {
                self->setState(type, label, true);
                return;
            }
            self->refreshIwdAsync();
        }, Qt::QueuedConnection);
    });
    connect(worker, &QThread::finished, worker, &QObject::deleteLater);
    worker->start();
}

void NetworkBackend::toggleWifi() {
    if (m_netType != QStringLiteral("wifi") && m_netType != QStringLiteral("none")) {
        m_lastWiredCheckMs = 0;
        refresh();
        return;
    }

    QDBusMessage call = QDBusMessage::createMethodCall(
        QStringLiteral("net.connman.iwd"),
        QStringLiteral("/"),
        QStringLiteral("org.freedesktop.DBus.ObjectManager"),
        QStringLiteral("GetManagedObjects")
    );
    QDBusPendingCall pending = QDBusConnection::systemBus().asyncCall(call, 500);
    auto *watcher = new QDBusPendingCallWatcher(pending, this);
    QPointer<NetworkBackend> self(this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [self](QDBusPendingCallWatcher *w) {
        const QDBusMessage reply = w->reply();
        w->deleteLater();
        if (!self) return;
        if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty()) {
            self->refresh();
            return;
        }

        const QDBusArgument arg = reply.arguments().at(0).value<QDBusArgument>();
        qs::net::ManagedObjectMap objs;
        arg >> objs;

        bool issued = false;
        for (auto it = objs.constBegin(); it != objs.constEnd(); ++it) {
            if (it.value().contains(QStringLiteral("net.connman.iwd.Adapter"))) {
                const bool cur = it.value().value(QStringLiteral("net.connman.iwd.Adapter")).value(QStringLiteral("Powered")).toBool();
                QDBusMessage setMsg = QDBusMessage::createMethodCall(
                    QStringLiteral("net.connman.iwd"),
                    it.key().path(),
                    QStringLiteral("org.freedesktop.DBus.Properties"),
                    QStringLiteral("Set")
                );
                setMsg << QStringLiteral("net.connman.iwd.Adapter")
                       << QStringLiteral("Powered")
                       << QVariant::fromValue(QDBusVariant(!cur));
                QDBusPendingCall setCall = QDBusConnection::systemBus().asyncCall(setMsg, 1000);
                auto *setWatcher = new QDBusPendingCallWatcher(setCall, self.data());
                connect(setWatcher, &QDBusPendingCallWatcher::finished, self.data(), [self](QDBusPendingCallWatcher *sw) {
                    sw->deleteLater();
                    if (!self) return;
                    self->m_lastWiredCheckMs = 0;
                    self->refresh();
                });
                issued = true;
            }
        }
        if (!issued) {
            self->refresh();
        }
    });
}
