#pragma once

#include <QObject>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

class LauncherRouterBackend : public QObject {
    Q_OBJECT
    QML_NAMED_ELEMENT(LauncherRouter)
    QML_SINGLETON

public:
    explicit LauncherRouterBackend(QObject *parent = nullptr) : QObject(parent) {}

    Q_INVOKABLE QVariantMap routeQuery(const QString &rawQuery, const QVariantMap &ctx) const;
};
