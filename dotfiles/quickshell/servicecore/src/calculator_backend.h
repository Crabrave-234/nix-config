#pragma once

#include <QObject>
#include <QVariant>
#include <QtQml/qqmlregistration.h>

class CalculatorBackend : public QObject {
    Q_OBJECT
    QML_NAMED_ELEMENT(Calculator)
    QML_SINGLETON

public:
    explicit CalculatorBackend(QObject *parent = nullptr) : QObject(parent) {}

    Q_INVOKABLE QVariant evaluateMath(const QString &raw) const;
    Q_INVOKABLE QVariant evaluateConversion(const QString &query) const;

    static QVariant evalMathStatic(const QString &raw);
    static QVariant evalConversionStatic(const QString &query);
};
