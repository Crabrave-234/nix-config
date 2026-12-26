#pragma once

#include <QDBusUnixFileDescriptor>
#include <QObject>
#include <QSocketNotifier>
#include <QTimer>
#include <QtQml/qqmlregistration.h>
#include <string>
#include <vector>

struct udev;
struct udev_monitor;

class PowerBackend : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool sysfsReady READ sysfsReady NOTIFY powerStateChanged)
    Q_PROPERTY(bool isPluggedIn READ isPluggedIn NOTIFY powerStateChanged)
    Q_PROPERTY(bool isCharging READ isCharging NOTIFY powerStateChanged)
    Q_PROPERTY(int batteryPct READ batteryPct NOTIFY powerStateChanged)
    Q_PROPERTY(int brightnessPct READ brightnessPct NOTIFY brightnessPctChanged)
    Q_PROPERTY(bool sleepInhibited READ sleepInhibited NOTIFY sleepInhibitedChanged)

public:
    explicit PowerBackend(QObject *parent = nullptr);
    ~PowerBackend() override;

    bool sysfsReady() const noexcept { return m_sysfsReady; }
    bool isPluggedIn() const noexcept { return m_isPluggedIn; }
    bool isCharging() const noexcept { return m_isCharging; }
    int batteryPct() const noexcept { return m_batteryPct; }
    int brightnessPct() const noexcept { return m_brightnessPct; }
    bool sleepInhibited() const noexcept { return m_inhibitFd.isValid(); }

    Q_INVOKABLE void refreshPowerState();
    Q_INVOKABLE void refreshBrightness();
    Q_INVOKABLE void setSleepInhibited(bool inhibit);
    Q_INVOKABLE void suspend();
    Q_INVOKABLE void reboot();
    Q_INVOKABLE void poweroff();

signals:
    void powerStateChanged();
    void brightnessPctChanged();
    void backlightChanged();
    void sleepInhibitedChanged();

private slots:
    void onUdevReadable();
    void onPrepareForSleep(bool goingToSleep);

private:
    void discoverDevices();
    void setupUdev();
    void setupLogin1();

    bool m_sysfsReady = false;
    bool m_isPluggedIn = false;
    bool m_isCharging = false;
    int m_batteryPct = 100;
    int m_brightnessPct = 50;

    std::vector<std::string> m_mainsOnlinePaths;
    std::vector<std::string> m_batStatusPaths;
    std::vector<std::string> m_batCapacityPaths;
    std::string m_backlightDir;

    udev *m_udev = nullptr;
    udev_monitor *m_udevMon = nullptr;
    QSocketNotifier *m_udevNotifier = nullptr;
    QTimer m_pollTimer;
    QDBusUnixFileDescriptor m_inhibitFd;
    bool m_inhibitPending = false;
    bool m_inhibitTarget = false;
};
