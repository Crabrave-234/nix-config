#include "system_monitor_backend.h"

#include <QDateTime>
#include <QMetaObject>
#include <QThread>
#include <algorithm>
#include <cmath>
#include <filesystem>

namespace fs = std::filesystem;
using namespace qs::sysfs;

SystemMonitorBackend::SystemMonitorBackend(QObject *parent) : QObject(parent) {
    m_timer.setInterval(1000);
    connect(&m_timer, &QTimer::timeout, this, &SystemMonitorBackend::refreshNow);

    m_statFd = openReadOnly("/proc/stat");
    m_memFd = openReadOnly("/proc/meminfo");
    m_cpuinfoFd = openReadOnly("/proc/cpuinfo");
    m_routeFd = openReadOnly("/proc/net/route");
    m_netDevFd = openReadOnly("/proc/net/dev");
}

void SystemMonitorBackend::setActive(bool active) {
    if (m_active == active) return;
    m_active = active;
    emit activeChanged();

    if (m_active) {
        if (!m_discovered) {
            discoverPaths();
        }
        m_timer.start();
    } else {
        m_timer.stop();
    }
}

void SystemMonitorBackend::discoverPaths() {
    m_discovered = true;
    QThread *worker = QThread::create([this]() {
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

        QMetaObject::invokeMethod(this, [this, cpuTempPath, cpuPowerPath, gpuTempPath, gpuBusyPath, gpuRtPath, batPath]() {
            if (!cpuTempPath.empty()) m_cpuTempFd = openReadOnly(cpuTempPath);
            if (!cpuPowerPath.empty()) m_cpuPowerFd = openReadOnly(cpuPowerPath);
            if (!gpuTempPath.empty()) m_gpuTempFd = openReadOnly(gpuTempPath);
            if (!gpuBusyPath.empty()) m_gpuBusyFd = openReadOnly(gpuBusyPath);
            if (!gpuRtPath.empty()) m_gpuRuntimeFd = openReadOnly(gpuRtPath);
            if (!batPath.empty()) m_batUeventFd = openReadOnly(batPath);
            if (m_active) refreshNow();
        }, Qt::QueuedConnection);
    });
    connect(worker, &QThread::finished, worker, &QObject::deleteLater);
    worker->start();
}

void SystemMonitorBackend::refreshNow() {
    sampleCpu();
    sampleMemory();
    sampleCpuClock();
    sampleNetwork();
    sampleThermalsAndGpu();
    sampleBattery();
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
    double total = 0.0;
    double idleAll = 0.0;
    for (int col = 1; col <= 7; ++col) {
        while (pos < line.size() && line[pos] == ' ') ++pos;
        const size_t start = pos;
        while (pos < line.size() && line[pos] >= '0' && line[pos] <= '9') ++pos;
        int64_t val = 0;
        if (!parseInt64(line.substr(start, pos - start), val)) break;
        total += static_cast<double>(val);
        if (col == 4 || col == 5) idleAll += static_cast<double>(val);
    }

    if (m_prevCpuTotal >= 0.0 && total > m_prevCpuTotal) {
        const double dTotal = total - m_prevCpuTotal;
        const double dIdle = idleAll - m_prevCpuIdle;
        m_cpuPct = std::clamp(static_cast<int>(std::llround(((dTotal - dIdle) / dTotal) * 100.0)), 0, 100);
        pushSample(m_cpuHist, m_cpuPct / 100.0);
    }
    m_prevCpuTotal = total;
    m_prevCpuIdle = idleAll;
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
        pushSample(m_memHist, m_memPct / 100.0);
    }
}

void SystemMonitorBackend::sampleCpuClock() {
    if (!m_cpuinfoFd) return;
    std::string buf(32768, '\0');
    const std::string_view sv = readFd(m_cpuinfoFd.get(), buf);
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
        m_cpuClockGhz = QString::number((sum / count) / 1000.0, 'f', 2);
    }
}

void SystemMonitorBackend::sampleNetwork() {
    if (m_routeFd) {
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
                        m_defaultIface = std::string(line.substr(0, t1));
                        break;
                    }
                }
            }
            if (nl == std::string_view::npos) break;
            pos = nl + 1;
        }
    }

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
                        pushSample(m_netDlHist, std::min(1.0, dlMb / peakScale));
                        pushSample(m_netUlHist, std::min(1.0, ulMb / peakScale));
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

void SystemMonitorBackend::sampleThermalsAndGpu() {
    char buf[128];
    int64_t val = 0;

    if (m_cpuTempFd && parseInt64(readFd(m_cpuTempFd.get(), buf), val) && val > 0) {
        m_cpuTempC = static_cast<int>(std::llround(static_cast<double>(val) / 1000.0));
    }
    if (m_cpuPowerFd && parseInt64(readFd(m_cpuPowerFd.get(), buf), val) && val > 0) {
        m_cpuPowerW = QString::number(static_cast<double>(val) / 1000000.0, 'f', 1);
    }
    if (m_gpuTempFd && parseInt64(readFd(m_gpuTempFd.get(), buf), val) && val > 0) {
        m_gpuTempC = static_cast<int>(std::llround(static_cast<double>(val) / 1000.0));
    }

    if (m_gpuBusyFd) {
        bool active = true;
        if (m_gpuRuntimeFd) {
            active = (trimView(readFd(m_gpuRuntimeFd.get(), buf)) == "active");
        }
        if (active && parseInt64(readFd(m_gpuBusyFd.get(), buf), val)) {
            m_gpuPct = std::clamp(static_cast<int>(val), 0, 100);
            pushSample(m_gpuHist, m_gpuPct / 100.0);
        }
    }
}

void SystemMonitorBackend::sampleBattery() {
    if (!m_batUeventFd) return;
    char buf[4096];
    const std::string_view sv = readFd(m_batUeventFd.get(), buf);
    const std::string_view st = findUeventValue(sv, "POWER_SUPPLY_STATUS");

    int64_t curI = 0, volI = 0, cnowI = 0, cfullI = 0;
    parseInt64(findUeventValue(sv, "POWER_SUPPLY_CURRENT_NOW"), curI);
    parseInt64(findUeventValue(sv, "POWER_SUPPLY_VOLTAGE_NOW"), volI);
    parseInt64(findUeventValue(sv, "POWER_SUPPLY_CHARGE_NOW"), cnowI);
    parseInt64(findUeventValue(sv, "POWER_SUPPLY_CHARGE_FULL"), cfullI);

    const double cur = static_cast<double>(curI);
    const double vol = static_cast<double>(volI);
    const double cnow = static_cast<double>(cnowI);
    const double cfull = static_cast<double>(cfullI);
    const double watts = (cur * vol) / 1e12;

    if (st == "Discharging" && watts > 0.1) {
        m_batPowerText = QStringLiteral("-") + QString::number(watts, 'f', 1) + QStringLiteral("W");
        m_batEtaText = (cur > 0.0 && cnow > 0.0) ? formatEta(cnow / cur) : QString();
    } else if (st == "Charging") {
        m_batPowerText = (watts > 0.1)
            ? QStringLiteral("+") + QString::number(watts, 'f', 1) + QStringLiteral("W")
            : QStringLiteral("AC");
        m_batEtaText = (cur > 0.0 && cfull > cnow) ? formatEta((cfull - cnow) / cur) : QStringLiteral("Charging");
    } else {
        m_batPowerText = QStringLiteral("AC");
        m_batEtaText = (st == "Full") ? QStringLiteral("Full") : QStringLiteral("Plugged");
    }
}

void SystemMonitorBackend::pushSample(std::array<double, kMaxSamples> &ring, double val) {
    const double clamped = std::clamp(val, 0.0, 1.0);
    std::move(ring.begin() + 1, ring.end(), ring.begin());
    ring.back() = clamped;
}

QVariantList SystemMonitorBackend::toVariantList(const std::array<double, kMaxSamples> &ring) {
    QVariantList out;
    out.reserve(kMaxSamples);
    for (double v : ring) out.append(v);
    return out;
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
    const int h = static_cast<int>(std::floor(hours));
    const int m = static_cast<int>(std::llround((hours - h) * 60.0));
    return QString::number(h) + QStringLiteral("h ") + QString::number(m) + QStringLiteral("m");
}
