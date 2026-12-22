#pragma once

#include <QObject>
#include <QtQml/qqmlregistration.h>

class HyprIpcBackend : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit HyprIpcBackend(QObject *parent = nullptr) : QObject(parent) {}

    Q_INVOKABLE int queryCapsLockState() const;
};
