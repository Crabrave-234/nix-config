#pragma once

#include <QObject>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>
#include <string_view>

class StatusIconsBackend : public QObject {
    Q_OBJECT
    QML_NAMED_ELEMENT(StatusIcons)
    QML_SINGLETON

public:
    explicit StatusIconsBackend(QObject *parent = nullptr) : QObject(parent) {}

    Q_INVOKABLE QString batterySymbol(bool isPluggedIn, bool isCharging, int pct) const;
    Q_INVOKABLE QString bluetoothBatterySymbol(int pct) const;
    Q_INVOKABLE QString volumeSymbol(bool muted, double volume) const;
    Q_INVOKABLE QString networkSymbol(const QString &netType, bool netPowered, const QString &netLabel) const;
    Q_INVOKABLE QString brightnessSymbol(int pct) const;
    Q_INVOKABLE QString appFallbackSymbol(const QString &appName, const QString &defaultSymbol = QStringLiteral("notifications")) const;
    Q_INVOKABLE QVariantMap fileStyleForExt(const QString &ext) const;

    static QVariantMap fileStyleForExtStatic(std::string_view extLower);
};
