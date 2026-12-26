#pragma once

#include "sysfs_utils.h"

#include <QList>
#include <QObject>
#include <QTimer>
#include <QtQml/qqmlregistration.h>
#include <array>
#include <cstdint>
#include <string>

class SystemMonitorBackend : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(int maxSamples READ maxSamples CONSTANT)

    Q_PROPERTY(int cpuPct READ cpuPct NOTIFY sampleTickChanged)
    Q_PROPERTY(QString cpuClockGhz READ cpuClockGhz NOTIFY sampleTickChanged)
    Q_PROPERTY(QString cpuPowerW READ cpuPowerW NOTIFY sampleTickChanged)
    Q_PROPERTY(int cpuTempC READ cpuTempC NOTIFY sampleTickChanged)

    Q_PROPERTY(int gpuPct READ gpuPct NOTIFY sampleTickChanged)
    Q_PROPERTY(int gpuTempC READ gpuTempC NOTIFY sampleTickChanged)
    Q_PROPERTY(QString gpuName READ gpuName CONSTANT)

    Q_PROPERTY(QString memUsedGb READ memUsedGb NOTIFY sampleTickChanged)
    Q_PROPERTY(QString memAvailGb READ memAvailGb NOTIFY sampleTickChanged)
    Q_PROPERTY(QString memTotalGb READ memTotalGb NOTIFY sampleTickChanged)
    Q_PROPERTY(int memPct READ memPct NOTIFY sampleTickChanged)

    Q_PROPERTY(double netDlMbps READ netDlMbps NOTIFY sampleTickChanged)
    Q_PROPERTY(double netUlMbps READ netUlMbps NOTIFY sampleTickChanged)
    Q_PROPERTY(QString netDlText READ netDlText NOTIFY sampleTickChanged)
    Q_PROPERTY(QString netUlText READ netUlText NOTIFY sampleTickChanged)
    Q_PROPERTY(QString netIface READ netIface NOTIFY sampleTickChanged)

    Q_PROPERTY(QString batPowerText READ batPowerText NOTIFY sampleTickChanged)
    Q_PROPERTY(QString batEtaText READ batEtaText NOTIFY sampleTickChanged)

    Q_PROPERTY(QList<double> cpuHist READ cpuHist NOTIFY sampleTickChanged)
    Q_PROPERTY(QList<double> gpuHist READ gpuHist NOTIFY sampleTickChanged)
    Q_PROPERTY(QList<double> memHist READ memHist NOTIFY sampleTickChanged)
    Q_PROPERTY(QList<double> netDlHist READ netDlHist NOTIFY sampleTickChanged)
    Q_PROPERTY(QList<double> netUlHist READ netUlHist NOTIFY sampleTickChanged)
    Q_PROPERTY(int sampleTick READ sampleTick NOTIFY sampleTickChanged)

public:
    static constexpr int kMaxSamples = 32;

    explicit SystemMonitorBackend(QObject *parent = nullptr);

    bool active() const noexcept { return m_active; }
    void setActive(bool active);
    int maxSamples() const noexcept { return kMaxSamples; }

    int cpuPct() const noexcept { return m_cpuPct; }
    QString cpuClockGhz() const { return m_cpuClockGhz; }
    QString cpuPowerW() const { return m_cpuPowerW; }
    int cpuTempC() const noexcept { return m_cpuTempC; }

    int gpuPct() const noexcept { return m_gpuPct; }
    int gpuTempC() const noexcept { return m_gpuTempC; }
    QString gpuName() const { return QStringLiteral("amdgpu"); }

    QString memUsedGb() const { return m_memUsedGb; }
    QString memAvailGb() const { return m_memAvailGb; }
    QString memTotalGb() const { return m_memTotalGb; }
    int memPct() const noexcept { return m_memPct; }

    double netDlMbps() const noexcept { return m_netDlMbps; }
    double netUlMbps() const noexcept { return m_netUlMbps; }
    QString netDlText() const { return m_netDlText; }
    QString netUlText() const { return m_netUlText; }
    QString netIface() const { return m_netIface; }

    QString batPowerText() const { return m_batPowerText; }
    QString batEtaText() const { return m_batEtaText; }

    QList<double> cpuHist() const { return m_cpuHistList; }
    QList<double> gpuHist() const { return m_gpuHistList; }
    QList<double> memHist() const { return m_memHistList; }
    QList<double> netDlHist() const { return m_netDlHistList; }
    QList<double> netUlHist() const { return m_netUlHistList; }
    int sampleTick() const noexcept { return m_sampleTick; }

    Q_INVOKABLE void refreshNow();
    Q_INVOKABLE QString formatCompactRate(double mbPerSec) const;

signals:
    void activeChanged();
    void sampleTickChanged();

private:
    void discoverPaths();
    void openFds();
    void closeFds();
    void sampleCpu();
    void sampleMemory();
    void sampleCpuClock();
    void sampleNetwork();
    void sampleThermalsAndGpu();
    void sampleBattery();

    static void pushSample(std::array<double, kMaxSamples> &ring, QList<double> &list, double val);
    static QString formatRate(double mbPerSec, bool compact);
    static QString formatEta(double hours);

    bool m_active = false;
    bool m_discovered = false;
    QTimer m_timer;
    std::string m_cpuinfoBuf;

    std::string m_cpuTempPath;
    std::string m_cpuPowerPath;
    std::string m_gpuTempPath;
    std::string m_gpuBusyPath;
    std::string m_gpuRtPath;
    std::string m_batPath;

    qs::sysfs::FdHandle m_statFd;
    qs::sysfs::FdHandle m_memFd;
    qs::sysfs::FdHandle m_cpuinfoFd;
    qs::sysfs::FdHandle m_routeFd;
    qs::sysfs::FdHandle m_netDevFd;
    qs::sysfs::FdHandle m_cpuTempFd;
    qs::sysfs::FdHandle m_cpuPowerFd;
    qs::sysfs::FdHandle m_gpuTempFd;
    qs::sysfs::FdHandle m_gpuBusyFd;
    qs::sysfs::FdHandle m_gpuRuntimeFd;
    qs::sysfs::FdHandle m_batUeventFd;

    std::string m_defaultIface = "wlan0";
    int m_routeRefreshCounter = 0;

    bool m_hasPrevCpu = false;
    uint64_t m_prevCpuTotal = 0;
    uint64_t m_prevCpuIdle = 0;
    double m_prevRxBytes = -1.0;
    double m_prevTxBytes = -1.0;
    qint64 m_prevNetTimeMs = 0;

    int m_cpuPct = 0;
    QString m_cpuClockGhz = QStringLiteral("0.00");
    QString m_cpuPowerW = QStringLiteral("0.0");
    int m_cpuTempC = 0;

    int m_gpuPct = 0;
    int m_gpuTempC = 0;

    QString m_memUsedGb = QStringLiteral("0.0");
    QString m_memAvailGb = QStringLiteral("0.0");
    QString m_memTotalGb = QStringLiteral("0");
    int m_memPct = 0;

    double m_netDlMbps = 0.0;
    double m_netUlMbps = 0.0;
    QString m_netDlText = QStringLiteral("0 KB/s");
    QString m_netUlText = QStringLiteral("0 KB/s");
    QString m_netIface = QStringLiteral("wlan0");

    QString m_batPowerText = QStringLiteral("AC");
    QString m_batEtaText = QStringLiteral("Plugged");

    std::array<double, kMaxSamples> m_cpuHist{};
    std::array<double, kMaxSamples> m_gpuHist{};
    std::array<double, kMaxSamples> m_memHist{};
    std::array<double, kMaxSamples> m_netDlHist{};
    std::array<double, kMaxSamples> m_netUlHist{};
    QList<double> m_cpuHistList;
    QList<double> m_gpuHistList;
    QList<double> m_memHistList;
    QList<double> m_netDlHistList;
    QList<double> m_netUlHistList;
    int m_sampleTick = 0;
};
