#pragma once

#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

class SystemActionsBackend : public QObject {
    Q_OBJECT
    QML_NAMED_ELEMENT(SystemActions)
    QML_SINGLETON

public:
    explicit SystemActionsBackend(QObject *parent = nullptr) : QObject(parent) {}

    Q_INVOKABLE QVariant evaluateHexColor(const QString &query, const QString &categoryLabel = QStringLiteral("COLOR")) const;
    Q_INVOKABLE QVariantList evaluateSystemVerbs(const QString &query, const QString &categoryLabel = QStringLiteral("POWER & SYSTEM")) const;

    static QVariant evalHexStatic(const QString &query, const QString &categoryLabel = QStringLiteral("COLOR"));
    static QVariantList evalVerbsStatic(const QString &query, const QString &categoryLabel = QStringLiteral("POWER & SYSTEM"));
};
