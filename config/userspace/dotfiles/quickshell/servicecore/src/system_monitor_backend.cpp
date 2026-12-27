#include "system_monitor_backend.h"

#include <QDateTime>
#include <QMetaObject>
#include <QPointer>
#include <QThread>
#include <algorithm>
#include <cmath>
#include <filesystem>

namespace fs = std::filesystem;
using namespace qs::sysfs;

SystemMonitorBackend::SystemMonitorBackend(QObject *parent) : QObject(parent) {
    m_timer.setInterval(1000);
    connect(&m_timer, &QTimer::timeout, this, &SystemMonitorBackend::refreshNow);

    m_cpuHistList.fill(0.0, kMaxSamples);
    m_gpuHistList.fill(0.0, kMaxSamples);
    m_memHistList.fill(0.0, kMaxSamples);
    m_netDlHistList.fill(0.0, kMaxSamples);
    m_netUlHistList.fill(0.0, kMaxSamples);
}

void SystemMonitorBackend::openFds() {
    if (!m_statFd) m_statFd = openReadOnly("/proc/stat");
    if (!m_memFd) m_memFd = openReadOnly("/proc/meminfo");
    if (!m_routeFd) m_routeFd = openReadOnly("/proc/net/route");
    if (!m_netDevFd) m_netDevFd = openReadOnly("/proc/net/dev");
    m_routeRefreshCounter = 0;
    m_batPollCounter = 0;
}

void SystemMonitorBackend::closeFds() {
    m_statFd.reset();
    m_memFd.reset();
    m_routeFd.reset();
    m_netDevFd.reset();
    m_hasPrevCpu = false;
    m_prevRxBytes = -1.0;
    m_prevTxBytes = -1.0;
    m_prevNetTimeMs = 0;
}

void SystemMonitorBackend::setActive(bool active) {
    if (m_active == active) return;
    m_active = active;
    emit activeChanged();

    if (m_active) {
        openFds();
        if (!m_discovered) {
            discoverPaths();
        } else {
            refreshNow();
        }
        m_timer.start();
    } else {
        m_timer.stop();
        closeFds();
    }
}

void SystemMonitorBackend::discoverPaths() {
    m_discovered = true;
    QPointer<SystemMonitorBackend> self(this);
    QThread *worker = QThread::create([self]() {
        std::string cpuTempPath, cpuPowerPath, gpuTempPath, gpuBusyPath, gpuRtPath, batPath;
        std::error_code ec;

        for (const auto &entry : fs::directory_iterator("/sys/class/hwmon", ec)) {
            if (ec) break;
            const std::string dir = entry.path().string();
            const std::string name = readFileSmall(dir + "/name");
            if (name == "k10temp" && cpuTempPath.empty()) {
                cpuTempPath = dir + "/temp1_input";
            } else if (name == "amdgpu") {
                if (cpuPowerPath.empty()) cpuPowerPath = dir + "/power1_input";
                if (gpuTempPath.empty()) gpuTempPath = dir + "/temp1_input";
            }
        }

        ec.clear();
        for (const auto &entry : fs::directory_iterator("/sys/class/drm", ec)) {
            if (ec) break;
            const std::string base = entry.path().filename().string();
            if (base.rfind("card", 0) != 0) continue;
            const std::string devDir = entry.path().string() + "/device";
            const std::string busyPath = devDir + "/gpu_busy_percent";
            if (!fs::exists(busyPath, ec)) continue;
            const std::string rtPath = devDir + "/power/runtime_status";
            const std::string rt = readFileSmall(rtPath);
            if (rt == "active" || rt.empty()) {
                gpuBusyPath = busyPath;
                if (!rt.empty()) gpuRtPath = rtPath;
                break;
            }
        }

        ec.clear();
        for (const auto &entry : fs::directory_iterator("/sys/class/power_supply", ec)) {
            if (ec) break;
            const std::string base = entry.path().filename().string();
            if (base.rfind("BAT", 0) == 0) {
                batPath = entry.path().string() + "/uevent";
                break;
            }
        }

        if (!self) return;
        QMetaObject::invokeMethod(self.data(), [self, cpuTempPath, cpuPowerPath, gpuTempPath, gpuBusyPath, gpuRtPath, batPath]() {
            if (!self) return;
            self->m_cpuTempPath = cpuTempPath;
            self->m_cpuPowerPath = cpuPowerPath;
            self->m_gpuTempPath = gpuTempPath;
            self->m_gpuBusyPath = gpuBusyPath;
            self->m_gpuRtPath = gpuRtPath;
            self->m_batPath = batPath;
            if (self->m_active) {
                self->openFds();
                self->refreshNow();
            }
        }, Qt::QueuedConnection);
    });
    connect(worker, &QThread::finished, worker, &QObject::deleteLater);
    worker->start();
}

void SystemMonitorBackend::refreshNow() {
    sampleCpu();
    sampleMemory();
    sampleNetwork();
    const bool includeBattery = (m_batPollCounter == 0);
    m_batPollCounter = (m_batPollCounter + 1) % 5;
    sampleSlowAsync(includeBattery);
    m_sampleTick += 1;
    emit sampleTickChanged();
}

void SystemMonitorBackend::sampleCpu() {
    if (!m_statFd) return;
    char buf[4096];
    const std::string_view sv = readFd(m_statFd.get(), buf);
    const size_t nl = sv.find('\n');
    const std::string_view line = (nl == std::string_view::npos) ? sv : sv.substr(0, nl);
    if (line.rfind("cpu ", 0) != 0) return;

    size_t pos = 3;
    uint64_t total = 0;
    uint64_t idleAll = 0;
    for (int col = 1; col <= 8; ++col) {
        while (pos < line.size() && line[pos] == ' ') ++pos;
        const size_t start = pos;
        while (pos < line.size() && line[pos] >= '0' && line[pos] <= '9') ++pos;
        if (pos == start) break;
        int64_t val = 0;
        if (!parseInt64(line.substr(start, pos - start), val) || val < 0) break;
        total += static_cast<uint64_t>(val);
        if (col == 4 || col == 5) idleAll += static_cast<uint64_t>(val);
    }

    if (m_hasPrevCpu && total > m_prevCpuTotal) {
        const uint64_t dTotal = total - m_prevCpuTotal;
        const uint64_t dIdle = (idleAll >= m_prevCpuIdle) ? (idleAll - m_prevCpuIdle) : 0;
        const double pct = (static_cast<double>(dTotal - std::min(dIdle, dTotal)) / static_cast<double>(dTotal)) * 100.0;
        m_cpuPct = std::clamp(static_cast<int>(std::llround(pct)), 0, 100);
        pushSample(m_cpuHist, m_cpuHistList, m_cpuPct / 100.0);
    }
    m_prevCpuTotal = total;
    m_prevCpuIdle = idleAll;
    m_hasPrevCpu = true;
}

void SystemMonitorBackend::sampleMemory() {
    if (!m_memFd) return;
    char buf[4096];
    const std::string_view sv = readFd(m_memFd.get(), buf);
    double totKb = 0.0;
    double availKb = 0.0;
    bool gotTot = false;
    bool gotAvail = false;

    size_t pos = 0;
    while (pos < sv.size() && (!gotTot || !gotAvail)) {
        const size_t nl = sv.find('\n', pos);
        const std::string_view line = (nl == std::string_view::npos) ? sv.substr(pos) : sv.substr(pos, nl - pos);
        if (line.rfind("MemTotal:", 0) == 0) {
            int64_t v = 0;
            if (parseInt64(line.substr(9), v)) {
                totKb = static_cast<double>(v);
                gotTot = true;
            }
        } else if (line.rfind("MemAvailable:", 0) == 0) {
            int64_t v = 0;
            if (parseInt64(line.substr(13), v)) {
                availKb = static_cast<double>(v);
                gotAvail = true;
            }
        }
        if (nl == std::string_view::npos) break;
        pos = nl + 1;
    }

    if (gotTot && gotAvail && totKb > 0.0) {
        const double usedKb = std::max(0.0, totKb - availKb);
        m_memPct = std::clamp(static_cast<int>(std::llround((usedKb / totKb) * 100.0)), 0, 100);
        m_memUsedGb = QString::number(usedKb / (1024.0 * 1024.0), 'f', 1);
        m_memAvailGb = QString::number(availKb / (1024.0 * 1024.0), 'f', 1);
        m_memTotalGb = QString::number(totKb / (1024.0 * 1024.0), 'f', 0);
        pushSample(m_memHist, m_memHistList, m_memPct / 100.0);
    }
}

void SystemMonitorBackend::sampleSlowAsync(bool includeBattery) {
    if (m_slowSampleInFlight) return;
    m_slowSampleInFlight = true;

    const std::string cpuTempPath = m_cpuTempPath;
    const std::string cpuPowerPath = m_cpuPowerPath;
    const std::string gpuTempPath = m_gpuTempPath;
    const std::string gpuBusyPath = m_gpuBusyPath;
    const std::string gpuRtPath = m_gpuRtPath;
    const std::string batPath = includeBattery ? m_batPath : std::string();

    QPointer<SystemMonitorBackend> self(this);
    QThread *worker = QThread::create([self, cpuTempPath, cpuPowerPath, gpuTempPath, gpuBusyPath, gpuRtPath, batPath]() {
        bool hasClock = false;
        QString cpuClockGhz;
        if (FdHandle fd = openReadOnly("/proc/cpuinfo")) {
            std::string cpuinfoBuf(32768, '\0');
            const std::string_view sv = readFd(fd.get(), cpuinfoBuf);
            double sum = 0.0;
            int count = 0;
            size_t pos = 0;
            while (pos < sv.size()) {
                const size_t hit = sv.find("cpu MHz", pos);
                if (hit == std::string_view::npos) break;
                const size_t colon = sv.find(':', hit);
                if (colon == std::string_view::npos) break;
                const size_t nl = sv.find('\n', colon);
                const std::string_view valView = (nl == std::string_view::npos)
                    ? sv.substr(colon + 1)
                    : sv.substr(colon + 1, nl - colon - 1);
                double mhz = 0.0;
                if (parseDouble(valView, mhz)) {
                    sum += mhz;
                    ++count;
                }
                if (nl == std::string_view::npos) break;
                pos = nl + 1;
            }
            if (count > 0) {
                hasClock = true;
                cpuClockGhz = QString::number((sum / count) / 1000.0, 'f', 2);
            }
        }

        int64_t val = 0;
        bool hasCpuTemp = false;
        int cpuTempC = 0;
        if (!cpuTempPath.empty() && parseInt64(readFileSmall(cpuTempPath), val) && val > 0) {
            hasCpuTemp = true;
            cpuTempC = static_cast<int>(std::llround(static_cast<double>(val) / 1000.0));
        }

        bool hasCpuPower = false;
        QString cpuPowerW;
        if (!cpuPowerPath.empty() && parseInt64(readFileSmall(cpuPowerPath), val) && val > 0) {
            hasCpuPower = true;
            cpuPowerW = QString::number(static_cast<double>(val) / 1000000.0, 'f', 1);
        }

        bool hasGpuTemp = false;
        int gpuTempC = 0;
        if (!gpuTempPath.empty() && parseInt64(readFileSmall(gpuTempPath), val) && val > 0) {
            hasGpuTemp = true;
            gpuTempC = static_cast<int>(std::llround(static_cast<double>(val) / 1000.0));
        }

        bool hasGpuPct = false;
        int gpuPct = 0;
        if (!gpuBusyPath.empty()) {
            bool active = true;
            if (!gpuRtPath.empty()) {
                active = (trimView(readFileSmall(gpuRtPath)) == "active");
            }
            if (active && parseInt64(readFileSmall(gpuBusyPath), val)) {
                hasGpuPct = true;
                gpuPct = std::clamp(static_cast<int>(val), 0, 100);
            }
        }

        bool hasBattery = false;
        QString batPowerText;
        QString batEtaText;
        if (!batPath.empty()) {
            if (FdHandle fd = openReadOnly(batPath)) {
                char buf[4096];
                const std::string_view sv = readFd(fd.get(), buf);
                if (!sv.empty()) {
                    hasBattery = true;
                    const std::string_view st = findUeventValue(sv, "POWER_SUPPLY_STATUS");

                    int64_t curI = 0, volI = 0, cnowI = 0, cfullI = 0;
                    int64_t powI = 0, enowI = 0, efullI = 0;
                    const bool hasCur = parseInt64(findUeventValue(sv, "POWER_SUPPLY_CURRENT_NOW"), curI);
                    const bool hasVol = parseInt64(findUeventValue(sv, "POWER_SUPPLY_VOLTAGE_NOW"), volI);
                    const bool hasCnow = parseInt64(findUeventValue(sv, "POWER_SUPPLY_CHARGE_NOW"), cnowI);
                    const bool hasCfull = parseInt64(findUeventValue(sv, "POWER_SUPPLY_CHARGE_FULL"), cfullI);
                    const bool hasPow = parseInt64(findUeventValue(sv, "POWER_SUPPLY_POWER_NOW"), powI);
                    const bool hasEnow = parseInt64(findUeventValue(sv, "POWER_SUPPLY_ENERGY_NOW"), enowI);
                    const bool hasEfull = parseInt64(findUeventValue(sv, "POWER_SUPPLY_ENERGY_FULL"), efullI);

                    double watts = 0.0;
                    double rate = 0.0;
                    double levelNow = 0.0;
                    double levelFull = 0.0;

                    if (hasPow && powI > 0) {
                        watts = static_cast<double>(powI) / 1e6;
                    } else if (hasCur && hasVol) {
                        watts = (static_cast<double>(curI) * static_cast<double>(volI)) / 1e12;
                    }

                    if (hasEnow && hasPow && powI > 0) {
                        rate = static_cast<double>(powI);
                        levelNow = static_cast<double>(enowI);
                        levelFull = hasEfull ? static_cast<double>(efullI) : 0.0;
                    } else if (hasCnow && hasCur && curI > 0) {
                        rate = static_cast<double>(curI);
                        levelNow = static_cast<double>(cnowI);
                        levelFull = hasCfull ? static_cast<double>(cfullI) : 0.0;
                    }

                    if (st == "Discharging" && watts > 0.1) {
                        batPowerText = QStringLiteral("-") + QString::number(watts, 'f', 1) + QStringLiteral("W");
                        batEtaText = (rate > 0.0 && levelNow > 0.0) ? formatEta(levelNow / rate) : QString();
                    } else if (st == "Charging") {
                        batPowerText = (watts > 0.1)
                            ? QStringLiteral("+") + QString::number(watts, 'f', 1) + QStringLiteral("W")
                            : QStringLiteral("AC");
                        batEtaText = (rate > 0.0 && levelFull > levelNow) ? formatEta((levelFull - levelNow) / rate) : QStringLiteral("Charging");
                    } else {
                        batPowerText = QStringLiteral("AC");
                        batEtaText = (st == "Full") ? QStringLiteral("Full") : QStringLiteral("Plugged");
                    }
                }
            }
        }

        if (!self) return;
        QMetaObject::invokeMethod(self.data(), [self, hasClock, cpuClockGhz, hasCpuTemp, cpuTempC,
                                                hasCpuPower, cpuPowerW, hasGpuTemp, gpuTempC,
                                                hasGpuPct, gpuPct, hasBattery, batPowerText, batEtaText]() {
            if (!self) return;
            self->m_slowSampleInFlight = false;
            if (hasClock) self->m_cpuClockGhz = cpuClockGhz;
            if (hasCpuTemp) self->m_cpuTempC = cpuTempC;
            if (hasCpuPower) self->m_cpuPowerW = cpuPowerW;
            if (hasGpuTemp) self->m_gpuTempC = gpuTempC;
            if (hasGpuPct) {
                self->m_gpuPct = gpuPct;
                pushSample(self->m_gpuHist, self->m_gpuHistList, gpuPct / 100.0);
            }
            if (hasBattery) {
                self->m_batPowerText = batPowerText;
                self->m_batEtaText = batEtaText;
            }
            if (self->m_active) {
                self->m_sampleTick += 1;
                emit self->sampleTickChanged();
            }
        }, Qt::QueuedConnection);
    });
    connect(worker, &QThread::finished, worker, &QObject::deleteLater);
    worker->start();
}

void SystemMonitorBackend::sampleNetwork() {
    if (m_routeFd && m_routeRefreshCounter == 0) {
        char rbuf[4096];
        const std::string_view rsv = readFd(m_routeFd.get(), rbuf);
        size_t pos = rsv.find('\n');
        if (pos != std::string_view::npos) ++pos;
        while (pos != std::string_view::npos && pos < rsv.size()) {
            const size_t nl = rsv.find('\n', pos);
            const std::string_view line = (nl == std::string_view::npos) ? rsv.substr(pos) : rsv.substr(pos, nl - pos);
            const size_t t1 = line.find_first_of(" \t");
            if (t1 != std::string_view::npos) {
                const size_t dStart = line.find_first_not_of(" \t", t1);
                if (dStart != std::string_view::npos) {
                    const size_t dEnd = line.find_first_of(" \t", dStart);
                    const std::string_view dest = (dEnd == std::string_view::npos)
                        ? line.substr(dStart)
                        : line.substr(dStart, dEnd - dStart);
                    if (dest == "00000000") {
                        const std::string_view newIface = line.substr(0, t1);
                        if (newIface != m_defaultIface) {
                            m_defaultIface.assign(newIface.data(), newIface.size());
                            m_prevRxBytes = -1.0;
                            m_prevTxBytes = -1.0;
                            m_prevNetTimeMs = 0;
                        }
                        break;
                    }
                }
            }
            if (nl == std::string_view::npos) break;
            pos = nl + 1;
        }
    }
    m_routeRefreshCounter = (m_routeRefreshCounter + 1) % 5;

    if (!m_netDevFd) return;
    char buf[8192];
    const std::string_view sv = readFd(m_netDevFd.get(), buf);
    size_t pos = 0;
    int lineIdx = 0;
    while (pos < sv.size()) {
        const size_t nl = sv.find('\n', pos);
        const std::string_view line = (nl == std::string_view::npos) ? sv.substr(pos) : sv.substr(pos, nl - pos);
        if (lineIdx >= 2) {
            const size_t colon = line.find(':');
            if (colon != std::string_view::npos) {
                const std::string_view iface = trimView(line.substr(0, colon));
                if (iface == m_defaultIface) {
                    std::string_view rest = line.substr(colon + 1);
                    double rx = 0.0;
                    double tx = 0.0;
                    size_t p = 0;
                    for (int col = 0; col <= 8; ++col) {
                        while (p < rest.size() && (rest[p] == ' ' || rest[p] == '\t')) ++p;
                        const size_t start = p;
                        while (p < rest.size() && rest[p] >= '0' && rest[p] <= '9') ++p;
                        int64_t v = 0;
                        if (!parseInt64(rest.substr(start, p - start), v)) break;
                        if (col == 0) rx = static_cast<double>(v);
                        if (col == 8) tx = static_cast<double>(v);
                    }
                    const qint64 nowMs = QDateTime::currentMSecsSinceEpoch();
                    m_netIface = QString::fromUtf8(iface.data(), static_cast<qsizetype>(iface.size()));
                    if (m_prevRxBytes >= 0.0 && m_prevNetTimeMs > 0) {
                        const double dt = std::max(0.2, static_cast<double>(nowMs - m_prevNetTimeMs) / 1000.0);
                        const double dlMb = std::max(0.0, (rx - m_prevRxBytes) / (1024.0 * 1024.0) / dt);
                        const double ulMb = std::max(0.0, (tx - m_prevTxBytes) / (1024.0 * 1024.0) / dt);
                        m_netDlMbps = dlMb;
                        m_netUlMbps = ulMb;
                        m_netDlText = formatRate(dlMb, false);
                        m_netUlText = formatRate(ulMb, false);
                        const double peakScale = std::max({5.0, dlMb * 1.2, ulMb * 1.2});
                        pushSample(m_netDlHist, m_netDlHistList, std::min(1.0, dlMb / peakScale));
                        pushSample(m_netUlHist, m_netUlHistList, std::min(1.0, ulMb / peakScale));
                    }
                    m_prevRxBytes = rx;
                    m_prevTxBytes = tx;
                    m_prevNetTimeMs = nowMs;
                    break;
                }
            }
        }
        ++lineIdx;
        if (nl == std::string_view::npos) break;
        pos = nl + 1;
    }
}



void SystemMonitorBackend::pushSample(std::array<double, kMaxSamples> &ring, QList<double> &list, double val) {
    const double clamped = std::clamp(val, 0.0, 1.0);
    std::move(ring.begin() + 1, ring.end(), ring.begin());
    ring.back() = clamped;
    std::copy(ring.begin(), ring.end(), list.begin());
}

QString SystemMonitorBackend::formatRate(double mbPerSec, bool compact) {
    if (mbPerSec >= 1.0) return QString::number(mbPerSec, 'f', 1) + (compact ? QStringLiteral("M") : QStringLiteral(" MB/s"));
    const double kb = mbPerSec * 1024.0;
    if (kb >= 1.0) return QString::number(std::llround(kb)) + (compact ? QStringLiteral("K") : QStringLiteral(" KB/s"));
    return compact ? QStringLiteral("0K") : QStringLiteral("0 KB/s");
}

QString SystemMonitorBackend::formatCompactRate(double mbPerSec) const {
    return formatRate(mbPerSec, true);
}

QString SystemMonitorBackend::formatEta(double hours) {
    const long long totalMin = std::max<long long>(0, std::llround(hours * 60.0));
    const long long h = totalMin / 60;
    const long long m = totalMin % 60;
    return QString::number(h) + QStringLiteral("h ") + QString::number(m) + QStringLiteral("m");
}
