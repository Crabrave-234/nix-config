#include "paths_backend.h"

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
