#pragma once

#include <QJSValue>
#include <QObject>
#include <QtQml/qqmlregistration.h>

class PathsBackend : public QObject {
    Q_OBJECT
    QML_NAMED_ELEMENT(Paths)
    QML_SINGLETON

public:
    explicit PathsBackend(QObject *parent = nullptr) : QObject(parent) {}

    Q_INVOKABLE QString resolveHomeDir(const QString &envHome, const QString &envUser) const;
    Q_INVOKABLE QString normalizeFilePath(const QString &rawPath, const QString &homeDir, const QString &wallpapersDir) const;
    Q_INVOKABLE QString toFileUrl(const QString &path) const;
    Q_INVOKABLE QString resolveIconSource(const QString &iconName, const QJSValue &iconPathFn, const QString &homeDir) const;
    Q_INVOKABLE QString pickRandomWallpaper(const QString &dir) const;

    static QString resolveIconStatic(const QString &iconName, const QJSValue &iconPathFn, const QString &homeDir);
    static QString toFileUrlStatic(const QString &path);
};
