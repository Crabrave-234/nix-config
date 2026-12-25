#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

class ThemeTokenBackend : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QString path READ path WRITE setPath NOTIFY pathChanged)
    Q_PROPERTY(QVariantMap tokens READ tokens NOTIFY tokensChanged)

public:
    explicit ThemeTokenBackend(QObject *parent = nullptr);

    QString path() const { return m_path; }
    void setPath(const QString &path);
    QVariantMap tokens() const { return m_tokens; }

    Q_INVOKABLE void reload();

signals:
    void pathChanged();
    void tokensChanged();

private slots:
    void onWatchedChanged(const QString &changedPath);

private:
    void ensureWatch();

    QString m_path;
    QVariantMap m_tokens;
    QFileSystemWatcher m_watcher;
};
