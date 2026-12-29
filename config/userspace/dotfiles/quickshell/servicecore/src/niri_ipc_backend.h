#pragma once

#include <QByteArray>
#include <QLocalSocket>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

class NiriIpcBackend : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(int stateTick READ stateTick NOTIFY stateChanged)
    Q_PROPERTY(QVariantList workspaces READ workspaces NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap focusedWorkspace READ focusedWorkspace NOTIFY stateChanged)
    Q_PROPERTY(QString focusedOutputName READ focusedOutputName NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap activeToplevel READ activeToplevel NOTIFY stateChanged)
    Q_PROPERTY(bool overviewOpen READ overviewOpen NOTIFY stateChanged)

public:
    explicit NiriIpcBackend(QObject *parent = nullptr);

    int stateTick() const { return m_stateTick; }
    QVariantList workspaces() const { return m_workspaces; }
    QVariantMap focusedWorkspace() const { return m_focusedWorkspace; }
    QString focusedOutputName() const { return m_focusedOutputName; }
    QVariantMap activeToplevel() const { return m_activeToplevel; }
    bool overviewOpen() const { return m_overviewOpen; }

    Q_INVOKABLE void startEventStream();
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void focusWorkspace(int idx) const;
    Q_INVOKABLE void quit() const;

signals:
    void stateChanged();

private:
    void connectEventStream();
    void onEventData();
    QJsonObject sendRequest(const QByteArray &requestLine) const;
    void sendAction(const QByteArray &requestLine) const;

    QString m_socketPath;
    QLocalSocket m_eventSocket;
    mutable QLocalSocket m_cmdSocket;
    QByteArray m_eventBuffer;
    QTimer m_debounceTimer;
    QTimer m_reconnectTimer;
    bool m_eventStreamEnabled = false;
    bool m_needsOverviewSync = true;

    int m_stateTick = 0;
    QVariantList m_workspaces;
    QVariantMap m_focusedWorkspace;
    QString m_focusedOutputName;
    QVariantMap m_activeToplevel;
    bool m_overviewOpen = false;
};
