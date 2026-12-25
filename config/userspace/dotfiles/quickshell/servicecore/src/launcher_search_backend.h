#pragma once

#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>
#include <atomic>

class LauncherSearchBackend : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QVariantList fileSearchItems READ fileSearchItems NOTIFY fileSearchItemsChanged)
    Q_PROPERTY(bool fileSearchBusy READ fileSearchBusy NOTIFY fileSearchBusyChanged)
    Q_PROPERTY(QVariantList clipboardItems READ clipboardItems NOTIFY clipboardItemsChanged)
    Q_PROPERTY(bool clipboardLoaded READ clipboardLoaded NOTIFY clipboardLoadedChanged)

public:
    explicit LauncherSearchBackend(QObject *parent = nullptr);
    ~LauncherSearchBackend() override;

    QVariantList fileSearchItems() const { return m_fileSearchItems; }
    bool fileSearchBusy() const noexcept { return m_fileSearchBusy; }
    QVariantList clipboardItems() const { return m_clipboardItems; }
    bool clipboardLoaded() const noexcept { return m_clipboardLoaded; }

    Q_INVOKABLE double calculateFuzzyScore(const QString &query, const QString &target, bool allowScatter = true) const;
    Q_INVOKABLE QVariantList searchEmojis(const QString &query, const QString &categoryLabel = QStringLiteral("EMOJI")) const;
    Q_INVOKABLE void startFileSearch(const QString &query, const QString &homeDir);
    Q_INVOKABLE void clearFileSearch();
    Q_INVOKABLE void loadClipboard();
    Q_INVOKABLE void clearClipboard();

signals:
    void fileSearchItemsChanged();
    void fileSearchBusyChanged();
    void clipboardItemsChanged();
    void clipboardLoadedChanged();

private:
    static double fuzzyScoreView(std::string_view q, std::string_view target, bool allowScatter);

    QVariantList m_fileSearchItems;
    bool m_fileSearchBusy = false;
    QVariantList m_clipboardItems;
    bool m_clipboardLoaded = false;
    std::atomic<uint64_t> m_searchSeq{0};
    std::atomic<uint64_t> m_clipSeq{0};
};
