#include "power_backend.h"
#include "sysfs_utils.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDBusPendingCallWatcher>
#include <QDBusReply>
#include <QPointer>
#include <algorithm>
#include <cmath>
#include <cstring>
#include <filesystem>
#include <libudev.h>

namespace fs = std::filesystem;
using namespace qs::sysfs;

PowerBackend::PowerBackend(QObject *parent) : QObject(parent) {
    discoverDevices();
    refreshPowerState();
    refreshBrightness();
    setupUdev();
    setupLogin1();

    // Many laptop kernels don't emit uevents for every 1% capacity change.
    m_pollTimer.setInterval(30000);
    connect(&m_pollTimer, &QTimer::timeout, this, &PowerBackend::refreshPowerState);
    m_pollTimer.start();
}

PowerBackend::~PowerBackend() {
    if (m_udevNotifier) {
        m_udevNotifier->setEnabled(false);
    }
    if (m_udevMon) {
        udev_monitor_unref(m_udevMon);
        m_udevMon = nullptr;
    }
    if (m_udev) {
        udev_unref(m_udev);
        m_udev = nullptr;
    }
}

void PowerBackend::discoverDevices() {
    std::error_code ec;
    for (const auto &entry : fs::directory_iterator("/sys/class/power_supply", ec)) {
        if (ec) break;
        const std::string dir = entry.path().string();
        const std::string type = readFileSmall(dir + "/type");
        if (type == "Mains") {
            m_mainsOnlinePaths.push_back(dir + "/online");
        } else if (type == "Battery") {
            m_batStatusPaths.push_back(dir + "/status");
            m_batCapacityPaths.push_back(dir + "/capacity");
        }
    }

    ec.clear();
    for (const auto &entry : fs::directory_iterator("/sys/class/backlight", ec)) {
        if (ec) break;
        m_backlightDir = entry.path().string();
        break;
    }
}

void PowerBackend::refreshPowerState() {
    bool sawMains = false;
    bool nextPlugged = false;
    for (const auto &p : m_mainsOnlinePaths) {
        const std::string val = readFileSmall(p);
        if (!val.empty()) {
            sawMains = true;
            if (val == "1") nextPlugged = true;
        }
    }

    bool sawBat = false;
    bool nextCharging = false;
    for (const auto &p : m_batStatusPaths) {
        const std::string val = readFileSmall(p);
        if (!val.empty()) {
            sawBat = true;
            if (val == "Charging") nextCharging = true;
        }
    }

    int nextPct = m_batteryPct;
    bool sawPct = false;
    int pctSum = 0;
    int pctCount = 0;
    for (const auto &p : m_batCapacityPaths) {
        int64_t val = 0;
        if (parseInt64(readFileSmall(p), val)) {
            pctSum += std::clamp(static_cast<int>(val), 0, 100);
            ++pctCount;
        }
    }
    if (pctCount > 0) {
        sawPct = true;
        nextPct = pctSum / pctCount;
    }

    const bool changed = (!m_sysfsReady && (sawMains || sawBat || sawPct))
        || (sawMains && nextPlugged != m_isPluggedIn)
        || (sawBat && nextCharging != m_isCharging)
        || (sawPct && nextPct != m_batteryPct);

    if (sawMains) m_isPluggedIn = nextPlugged;
    if (sawBat) m_isCharging = nextCharging;
    if (sawPct) m_batteryPct = nextPct;
    if (sawMains || sawBat || sawPct) m_sysfsReady = true;

    if (changed) emit powerStateChanged();
}

void PowerBackend::refreshBrightness() {
    if (m_backlightDir.empty()) return;
    int64_t cur = 0;
    int64_t maxV = 0;
    if (!parseInt64(readFileSmall(m_backlightDir + "/brightness"), cur)) return;
    if (!parseInt64(readFileSmall(m_backlightDir + "/max_brightness"), maxV) || maxV <= 0) return;

    const int pct = std::clamp(static_cast<int>(std::llround((static_cast<double>(cur) * 100.0) / static_cast<double>(maxV))), 0, 100);
    if (pct != m_brightnessPct) {
        m_brightnessPct = pct;
        emit brightnessPctChanged();
    }
}

void PowerBackend::setupUdev() {
    m_udev = udev_new();
    if (!m_udev) return;

    m_udevMon = udev_monitor_new_from_netlink(m_udev, "kernel");
    if (!m_udevMon) return;

    udev_monitor_filter_add_match_subsystem_devtype(m_udevMon, "backlight", nullptr);
    udev_monitor_filter_add_match_subsystem_devtype(m_udevMon, "power_supply", nullptr);
    udev_monitor_enable_receiving(m_udevMon);

    const int fd = udev_monitor_get_fd(m_udevMon);
    if (fd >= 0) {
        m_udevNotifier = new QSocketNotifier(fd, QSocketNotifier::Read, this);
        connect(m_udevNotifier, &QSocketNotifier::activated, this, &PowerBackend::onUdevReadable);
    }
}

void PowerBackend::onUdevReadable() {
    if (!m_udevMon) return;
    while (udev_device *dev = udev_monitor_receive_device(m_udevMon)) {
        const char *subsys = udev_device_get_subsystem(dev);
        const char *action = udev_device_get_action(dev);
        if (subsys && std::strcmp(subsys, "backlight") == 0 && action && std::strcmp(action, "change") == 0) {
            refreshBrightness();
            emit backlightChanged();
        } else if (subsys && std::strcmp(subsys, "power_supply") == 0) {
            refreshPowerState();
        }
        udev_device_unref(dev);
    }
}

void PowerBackend::setupLogin1() {
    QDBusConnection::systemBus().connect(
        QStringLiteral("org.freedesktop.login1"),
        QStringLiteral("/org/freedesktop/login1"),
        QStringLiteral("org.freedesktop.login1.Manager"),
        QStringLiteral("PrepareForSleep"),
        this,
        SLOT(onPrepareForSleep(bool))
    );
}

void PowerBackend::onPrepareForSleep(bool goingToSleep) {
    if (!goingToSleep) {
        refreshPowerState();
    }
}

void PowerBackend::setSleepInhibited(bool inhibit) {
    m_inhibitTarget = inhibit;
    if (inhibit == m_inhibitFd.isValid() && !m_inhibitPending) return;
    if (!inhibit) {
        m_inhibitFd = QDBusUnixFileDescriptor();
        emit sleepInhibitedChanged();
        return;
    }
    if (m_inhibitPending) return;

    m_inhibitPending = true;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QStringLiteral("org.freedesktop.login1"),
        QStringLiteral("/org/freedesktop/login1"),
        QStringLiteral("org.freedesktop.login1.Manager"),
        QStringLiteral("Inhibit")
    );
    msg << QStringLiteral("sleep")
        << QStringLiteral("Quickshell Caffeine")
        << QStringLiteral("Caffeine mode enabled")
        << QStringLiteral("block");
    QDBusPendingCall pending = QDBusConnection::systemBus().asyncCall(msg, 2000);
    auto *watcher = new QDBusPendingCallWatcher(pending, this);
    QPointer<PowerBackend> self(this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [self](QDBusPendingCallWatcher *w) {
        const QDBusReply<QDBusUnixFileDescriptor> reply = *w;
        w->deleteLater();
        if (!self) return;
        self->m_inhibitPending = false;
        if (!self->m_inhibitTarget) return;
        if (reply.isValid()) {
            self->m_inhibitFd = reply.value();
            emit self->sleepInhibitedChanged();
        }
    });
}

void PowerBackend::suspend() {
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QStringLiteral("org.freedesktop.login1"),
        QStringLiteral("/org/freedesktop/login1"),
        QStringLiteral("org.freedesktop.login1.Manager"),
        QStringLiteral("Suspend")
    );
    msg << false;
    QDBusConnection::systemBus().asyncCall(msg);
}

void PowerBackend::reboot() {
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QStringLiteral("org.freedesktop.login1"),
        QStringLiteral("/org/freedesktop/login1"),
        QStringLiteral("org.freedesktop.login1.Manager"),
        QStringLiteral("Reboot")
    );
    msg << false;
    QDBusConnection::systemBus().asyncCall(msg);
}

void PowerBackend::poweroff() {
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QStringLiteral("org.freedesktop.login1"),
        QStringLiteral("/org/freedesktop/login1"),
        QStringLiteral("org.freedesktop.login1.Manager"),
        QStringLiteral("PowerOff")
    );
    msg << false;
    QDBusConnection::systemBus().asyncCall(msg);
}
