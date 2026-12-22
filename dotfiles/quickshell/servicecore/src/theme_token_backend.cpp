#include "theme_token_backend.h"

#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTimer>

ThemeTokenBackend::ThemeTokenBackend(QObject *parent) : QObject(parent) {
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, &ThemeTokenBackend::onWatchedChanged);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &ThemeTokenBackend::onWatchedChanged);
}

void ThemeTokenBackend::setPath(const QString &path) {
    if (m_path == path) return;
    const QStringList curFiles = m_watcher.files();
    if (!curFiles.isEmpty()) m_watcher.removePaths(curFiles);
    const QStringList curDirs = m_watcher.directories();
    if (!curDirs.isEmpty()) m_watcher.removePaths(curDirs);

    m_path = path;
    emit pathChanged();
    ensureWatch();
    reload();
}

void ThemeTokenBackend::ensureWatch() {
    if (m_path.isEmpty()) return;
    const QFileInfo fi(m_path);
    const QString dir = fi.absolutePath();
    if (!dir.isEmpty() && !m_watcher.directories().contains(dir) && QFileInfo::exists(dir)) {
        m_watcher.addPath(dir);
    }
    if (fi.exists() && !m_watcher.files().contains(m_path)) {
        m_watcher.addPath(m_path);
    }
}

void ThemeTokenBackend::onWatchedChanged(const QString &changedPath) {
    if (changedPath == m_path || changedPath == QFileInfo(m_path).absolutePath()) {
        // Re-arm watch in case matugen replaced the file atomically (new inode)
        QTimer::singleShot(30, this, [this]() {
            ensureWatch();
            reload();
        });
    }
}

void ThemeTokenBackend::reload() {
    if (m_path.isEmpty()) return;
    QFile f(m_path);
    if (!f.open(QIODevice::ReadOnly)) return;
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    if (!doc.isObject()) return;
    const QVariantMap next = doc.object().toVariantMap();
    if (next != m_tokens) {
        m_tokens = next;
        emit tokensChanged();
    }
}
