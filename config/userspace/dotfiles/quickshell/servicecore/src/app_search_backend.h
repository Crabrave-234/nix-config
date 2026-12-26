#pragma once

#include <QJSValue>
#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>
#include <string_view>

class AppSearchBackend : public QObject {
    Q_OBJECT
    QML_NAMED_ELEMENT(AppSearch)
    QML_SINGLETON

public:
    explicit AppSearchBackend(QObject *parent = nullptr) : QObject(parent) {}

    Q_INVOKABLE double calculateFuzzyScore(const QString &q, const QString &target, bool allowScatter = true) const;
    Q_INVOKABLE QVariantList indexApplications(const QVariantList &apps, const QJSValue &iconPathFn, const QString &homeDir) const;
    Q_INVOKABLE QVariantList buildDefaultApps(const QVariantList &indexedApps, const QString &categoryLabel = QStringLiteral("APPLICATIONS")) const;
    Q_INVOKABLE QVariantList searchIndexedApps(const QString &query, const QVariantList &indexedApps, int maxResults = 20, const QString &categoryLabel = QString()) const;

    static QVariantList searchStatic(const QString &query, const QVariantList &indexedApps, int maxResults, const QString &categoryLabel);
    static double fuzzyScoreView(std::string_view q, std::string_view target, bool allowScatter = true);
    static double fuzzyScoreStatic(const QString &q, const QString &target, bool allowScatter = true);
};
