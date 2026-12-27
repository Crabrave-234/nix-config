#pragma once

#include <QObject>
#include <QtQml/qqmlregistration.h>

class NetworkBackend : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QString netType READ netType NOTIFY stateChanged)
    Q_PROPERTY(QString netLabel READ netLabel NOTIFY stateChanged)
    Q_PROPERTY(bool netPowered READ netPowered NOTIFY stateChanged)

public:
    explicit NetworkBackend(QObject *parent = nullptr);

    QString netType() const { return m_netType; }
    QString netLabel() const { return m_netLabel; }
    bool netPowered() const noexcept { return m_netPowered; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void toggleWifi();

signals:
    void stateChanged();

private:
    bool detectWired(QString &outType, QString &outLabel) const;
    void refreshIwdAsync();
    void setState(const QString &type, const QString &label, bool powered);

    QString m_netType = QStringLiteral("none");
    QString m_netLabel = QStringLiteral("Disconnected");
    bool m_netPowered = true;
    bool m_refreshInFlight = false;
    bool m_wiredCheckInFlight = false;
    qint64 m_lastWiredCheckMs = 0;
    bool m_lastWiredFound = false;
    QString m_lastWiredType;
    QString m_lastWiredLabel;
};
