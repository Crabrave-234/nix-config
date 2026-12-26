#include "paths_backend.h"

#include <cctype>
#include <filesystem>
#include <random>
#include <string>
#include <string_view>
#include <vector>

namespace fs = std::filesystem;

QString PathsBackend::resolveHomeDir(const QString &envHome, const QString &envUser) const {
    if (!envHome.isEmpty()) return envHome;
    return QStringLiteral("/home/") + (!envUser.isEmpty() ? envUser : QStringLiteral("kaushik"));
}

QString PathsBackend::normalizeFilePath(const QString &rawPath, const QString &homeDir, const QString &wallpapersDir) const {
    QString clean = rawPath.trimmed();
    if (clean.isEmpty()) return {};
    if (clean.startsWith(QStringLiteral("file://"))) clean.remove(0, 7);
    if (clean.startsWith(QStringLiteral("~/"))) {
        clean = homeDir + clean.mid(1);
    } else if (!clean.startsWith(QLatin1Char('/'))) {
        clean = clean.contains(QLatin1Char('/'))
            ? (homeDir + QLatin1Char('/') + clean)
            : (wallpapersDir + QLatin1Char('/') + clean);
    }
    return clean;
}

QString PathsBackend::toFileUrlStatic(const QString &path) {
    const QString p = path.trimmed();
    if (p.isEmpty()) return {};
    return p.startsWith(QStringLiteral("file://")) ? p : (QStringLiteral("file://") + p);
}

QString PathsBackend::toFileUrl(const QString &path) const {
    return toFileUrlStatic(path);
}

QString PathsBackend::resolveIconStatic(const QString &iconName, const QJSValue &iconPathFn, const QString &homeDir) {
    const QString name = iconName.trimmed();
    if (name.isEmpty()) return {};
    if (name.startsWith(QLatin1Char('/')) || name.startsWith(QStringLiteral("file://"))) {
        return toFileUrlStatic(name);
    }

    QString resolved;
    if (iconPathFn.isCallable()) {
        QJSValue res = iconPathFn.call({QJSValue(name), QJSValue(true)});
        if (res.isString()) resolved = res.toString();
    }
    if (resolved.isEmpty() && name.compare(QStringLiteral("impala"), Qt::CaseInsensitive) == 0 && !homeDir.isEmpty()) {
        resolved = homeDir + QStringLiteral("/.local/share/icons/impala.png");
    }
    if (resolved.startsWith(QLatin1Char('/'))) {
        return QStringLiteral("file://") + resolved;
    }
    return resolved;
}

QString PathsBackend::resolveIconSource(const QString &iconName, const QJSValue &iconPathFn, const QString &homeDir) const {
    return resolveIconStatic(iconName, iconPathFn, homeDir);
}

QString PathsBackend::pickRandomWallpaper(const QString &dir) const {
    if (dir.isEmpty()) return {};
    static constexpr std::string_view kExts[] = {
        ".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".avif"
    };
    std::vector<std::string> candidates;
    std::error_code ec;
    for (const auto &entry : fs::directory_iterator(dir.toStdString(), fs::directory_options::skip_permission_denied, ec)) {
        if (ec) break;
        if (!entry.is_regular_file(ec)) {
            ec.clear();
            continue;
        }
        std::string ext = entry.path().extension().string();
        for (char &c : ext) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
        for (std::string_view allowed : kExts) {
            if (ext == allowed) {
                candidates.push_back(entry.path().string());
                break;
            }
        }
    }
    if (candidates.empty()) return {};
    static std::mt19937 rng(std::random_device{}());
    std::uniform_int_distribution<size_t> dist(0, candidates.size() - 1);
    return QString::fromStdString(candidates[dist(rng)]);
}
