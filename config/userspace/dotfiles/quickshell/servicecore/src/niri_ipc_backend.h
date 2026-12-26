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
    Q_PROPERTY(QVariantMap focusedWindowLayout READ focusedWindowLayout NOTIFY stateChanged)

public:
    explicit NiriIpcBackend(QObject *parent = nullptr);

    int stateTick() const { return m_stateTick; }
    QVariantList workspaces() const { return m_workspaces; }
    QVariantMap focusedWorkspace() const { return m_focusedWorkspace; }
    QString focusedOutputName() const { return m_focusedOutputName; }
    QVariantMap activeToplevel() const { return m_activeToplevel; }
    QVariantMap focusedWindowLayout() const { return m_focusedWindowLayout; }

    Q_INVOKABLE void startEventStream();
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void focusWorkspace(int idx) const;
    Q_INVOKABLE void quit() const;
    Q_INVOKABLE int queryCapsLockState() const;

signals:
    void stateChanged();

private:
    QString socketPath() const;
    void connectEventStream();
    void onEventData();
    QJsonObject sendRequest(const QByteArray &requestLine) const;
    void sendAction(const QByteArray &requestLine) const;

    QLocalSocket m_eventSocket;
    QByteArray m_eventBuffer;
    QTimer m_debounceTimer;
    QTimer m_reconnectTimer;
    bool m_eventStreamEnabled = false;

    int m_stateTick = 0;
    QVariantList m_workspaces;
    QVariantMap m_focusedWorkspace;
    QString m_focusedOutputName;
    QVariantMap m_activeToplevel;
    QVariantMap m_focusedWindowLayout;
};
