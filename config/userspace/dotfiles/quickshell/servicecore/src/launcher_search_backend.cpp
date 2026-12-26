#include "launcher_search_backend.h"
#include "app_search_backend.h"
#include "emoji_table.h"
#include "status_icons_backend.h"

#include <QMetaObject>
#include <QPointer>
#include <QProcess>
#include <QRegularExpression>
#include <QThread>
#include <QVariantMap>
#include <algorithm>
#include <cctype>
#include <filesystem>
#include <string>
#include <string_view>
#include <vector>

namespace fs = std::filesystem;

namespace {

std::string toLowerAscii(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char c : sv) {
        out.push_back(static_cast<char>(std::tolower(c)));
    }
    return out;
}

bool containsCaseInsensitive(std::string_view haystack, std::string_view needleLower) {
    if (needleLower.empty()) return true;
    if (needleLower.size() > haystack.size()) return false;
    auto it = std::search(
        haystack.begin(), haystack.end(),
        needleLower.begin(), needleLower.end(),
        [](unsigned char a, unsigned char b) {
            return std::tolower(a) == b;
        }
    );
    return it != haystack.end();
}

bool isExcludedDir(std::string_view name, std::string_view relPath) {
    if (name == ".git" || name == ".cache" || name == "node_modules"
        || name == "__pycache__" || name == ".venv" || name == "target") {
        return true;
    }
    if (relPath == ".local/share/Trash" || relPath.ends_with("/.local/share/Trash")) {
        return true;
    }
    return false;
}

} // namespace

LauncherSearchBackend::LauncherSearchBackend(QObject *parent) : QObject(parent) {}

LauncherSearchBackend::~LauncherSearchBackend() {
    m_searchSeq.fetch_add(1, std::memory_order_relaxed);
    m_clipSeq.fetch_add(1, std::memory_order_relaxed);
}

double LauncherSearchBackend::calculateFuzzyScore(const QString &query, const QString &target, bool allowScatter) const {
    return AppSearchBackend::fuzzyScoreStatic(query.toLower(), target.toLower(), allowScatter);
}

QVariantList LauncherSearchBackend::searchEmojis(const QString &query, const QString &categoryLabel) const {
    const QString trimmed = query.trimmed();
    const QString lower = trimmed.toLower();
    if (!lower.startsWith(QStringLiteral("::")) && !lower.startsWith(QStringLiteral("emoji "))) {
        return {};
    }

    const QString qStr = lower.startsWith(QStringLiteral("::"))
        ? lower.mid(2).trimmed()
        : lower.mid(6).trimmed();
    const std::string q = qStr.toUtf8().toStdString();
    const int limit = q.empty() ? 25 : 40;
    const QString cat = categoryLabel.isEmpty() ? QStringLiteral("EMOJI") : categoryLabel;

    QVariantList results;
    results.reserve(limit);
    for (const auto &item : qs::emoji::kEmojis) {
        if (q.empty()
            || item.keywords.find(q) != std::string_view::npos
            || item.emoji.find(q) != std::string_view::npos
            || item.alias.find(q) != std::string_view::npos) {
            QVariantMap m;
            const QString e = QString::fromUtf8(item.emoji.data(), static_cast<qsizetype>(item.emoji.size()));
            const QString a = QString::fromUtf8(item.alias.data(), static_cast<qsizetype>(item.alias.size()));
            const QString d = QString::fromUtf8(item.desc.data(), static_cast<qsizetype>(item.desc.size()));
            m.insert(QStringLiteral("type"), QStringLiteral("copy"));
            m.insert(QStringLiteral("category"), cat);
            m.insert(QStringLiteral("text"), e);
            m.insert(QStringLiteral("title"), QStringLiteral(":") + a + QStringLiteral(":"));
            m.insert(QStringLiteral("subtitle"), d + QStringLiteral(" • Enter to copy ") + e);
            m.insert(QStringLiteral("iconChar"), e);
            m.insert(QStringLiteral("colorKey"), QStringLiteral("subtext0"));
            m.insert(QStringLiteral("badge"), QStringLiteral("EMOJI"));
            results.append(m);
            if (results.size() >= limit) break;
        }
    }
    return results;
}

void LauncherSearchBackend::clearClipboard() {
    m_clipSeq.fetch_add(1, std::memory_order_relaxed);
    if (m_clipboardLoaded) {
        m_clipboardLoaded = false;
        emit clipboardLoadedChanged();
    }
    if (!m_clipboardItems.isEmpty()) {
        m_clipboardItems.clear();
        emit clipboardItemsChanged();
    }
}

void LauncherSearchBackend::loadClipboard() {
    const uint64_t seq = m_clipSeq.fetch_add(1, std::memory_order_relaxed) + 1;
    QPointer<LauncherSearchBackend> self(this);
    QThread *worker = QThread::create([self, seq]() {
        QProcess proc;
        proc.start(QStringLiteral("cliphist"), {QStringLiteral("list")});
        QVariantList out;
        if (proc.waitForStarted(1000) && proc.waitForFinished(3000)) {
            static const QRegularExpression binRe(QStringLiteral("\\[\\[ binary data | \\]\\]"));
            const QByteArray raw = proc.readAllStandardOutput();
            const QList<QByteArray> lines = raw.split('\n');
            out.reserve(30);
            for (const QByteArray &rawLine : lines) {
                if (out.size() >= 30) break;
                const QString line = QString::fromUtf8(rawLine).trimmed();
                if (line.isEmpty()) continue;
                const qsizetype tabIdx = line.indexOf(QLatin1Char('\t'));
                if (tabIdx == -1) continue;
                const QString id = line.left(tabIdx).trimmed();
                const QString content = line.mid(tabIdx + 1).trimmed();
                const bool isBinary = content.contains(QStringLiteral("[[ binary data"));

                QVariantMap m;
                m.insert(QStringLiteral("type"), QStringLiteral("clipboard"));
                m.insert(QStringLiteral("id"), id);
                m.insert(QStringLiteral("title"), isBinary
                    ? (QStringLiteral("Image Snapshot (") + QString(content).remove(binRe) + QStringLiteral(")"))
                    : content);
                m.insert(QStringLiteral("subtitle"), QStringLiteral("Clip ID #") + id + QStringLiteral(" • Press Enter to Copy"));
                m.insert(QStringLiteral("isBinary"), isBinary);
                m.insert(QStringLiteral("iconChar"), isBinary ? QStringLiteral("image") : QStringLiteral("content_paste"));
                m.insert(QStringLiteral("colorKey"), QStringLiteral("teal"));
                m.insert(QStringLiteral("badge"), QStringLiteral("CLIPBOARD"));
                out.append(m);
            }
        }
        if (!self) return;
        QMetaObject::invokeMethod(self.data(), [self, seq, out]() {
            if (!self || self->m_clipSeq.load(std::memory_order_relaxed) != seq) return;
            self->m_clipboardItems = out;
            self->m_clipboardLoaded = true;
            emit self->clipboardItemsChanged();
            emit self->clipboardLoadedChanged();
        }, Qt::QueuedConnection);
    });
    connect(worker, &QThread::finished, worker, &QObject::deleteLater);
    worker->start();
}

void LauncherSearchBackend::clearFileSearch() {
    m_searchSeq.fetch_add(1, std::memory_order_relaxed);
    if (m_fileSearchBusy) {
        m_fileSearchBusy = false;
        emit fileSearchBusyChanged();
    }
    if (!m_fileSearchItems.isEmpty()) {
        m_fileSearchItems.clear();
        emit fileSearchItemsChanged();
    }
}

void LauncherSearchBackend::startFileSearch(const QString &query, const QString &homeDir) {
    const QString trimmed = query.trimmed();
    if (trimmed.size() < 2 || homeDir.isEmpty()) {
        clearFileSearch();
        return;
    }

    const uint64_t seq = m_searchSeq.fetch_add(1, std::memory_order_relaxed) + 1;
    if (!m_fileSearchBusy) {
        m_fileSearchBusy = true;
        emit fileSearchBusyChanged();
    }

    const std::string qLower = toLowerAscii(trimmed.toUtf8().toStdString());
    const std::string rootStr = homeDir.toStdString();
    const QString homeQ = homeDir;

    QPointer<LauncherSearchBackend> self(this);
    QThread *worker = QThread::create([self, seq, qLower, rootStr, homeQ]() {
        struct Hit {
            std::string path;
            std::string name;
            double score;
        };
        std::vector<Hit> hits;
        hits.reserve(16);

        std::error_code ec;
        fs::recursive_directory_iterator it(
            rootStr,
            fs::directory_options::skip_permission_denied,
            ec
        );
        const fs::recursive_directory_iterator end;
        while (!ec && it != end) {
            if (!self || self->m_searchSeq.load(std::memory_order_relaxed) != seq) {
                return;
            }
            const int depth = it.depth();
            const std::string name = it->path().filename().string();
            const std::string fullPath = it->path().string();
            std::string_view relPath = fullPath;
            if (relPath.size() > rootStr.size() + 1 && relPath.substr(0, rootStr.size()) == rootStr) {
                relPath.remove_prefix(rootStr.size() + 1);
            }

            if (it->is_directory(ec)) {
                if (depth >= 3 || isExcludedDir(name, relPath)) {
                    it.disable_recursion_pending();
                }
            } else if (it->is_regular_file(ec)) {
                if (containsCaseInsensitive(name, qLower) || containsCaseInsensitive(relPath, qLower)) {
                    const std::string nameLower = toLowerAscii(name);
                    hits.push_back({fullPath, name, AppSearchBackend::fuzzyScoreView(qLower, nameLower, true)});
                    if (hits.size() >= 15) break;
                }
            }
            ec.clear();
            it.increment(ec);
        }

        if (!self || self->m_searchSeq.load(std::memory_order_relaxed) != seq) {
            return;
        }

        std::sort(hits.begin(), hits.end(), [](const Hit &a, const Hit &b) {
            if (a.score != b.score) return a.score > b.score;
            return a.path.size() < b.path.size();
        });

        QVariantList out;
        out.reserve(static_cast<qsizetype>(hits.size()));
        for (const auto &h : hits) {
            const QString fullQ = QString::fromStdString(h.path);
            const QString nameQ = QString::fromStdString(h.name);
            const size_t dot = h.name.rfind('.');
            const std::string ext = (dot != std::string::npos) ? toLowerAscii(std::string_view(h.name).substr(dot + 1)) : std::string();
            const QVariantMap style = StatusIconsBackend::fileStyleForExtStatic(ext);
            QString sub = fullQ;
            if (sub.startsWith(homeQ)) sub.replace(0, homeQ.size(), QStringLiteral("~"));

            QVariantMap m;
            m.insert(QStringLiteral("type"), QStringLiteral("file"));
            m.insert(QStringLiteral("path"), fullQ);
            m.insert(QStringLiteral("title"), nameQ);
            m.insert(QStringLiteral("subtitle"), sub);
            m.insert(QStringLiteral("iconChar"), style.value(QStringLiteral("icon")));
            m.insert(QStringLiteral("colorKey"), style.value(QStringLiteral("colorKey")));
            m.insert(QStringLiteral("badge"), ext.empty() ? QStringLiteral("FILE") : QString::fromStdString(ext).toUpper());
            out.append(m);
        }

        if (!self) return;
        QMetaObject::invokeMethod(self.data(), [self, seq, out]() {
            if (!self || self->m_searchSeq.load(std::memory_order_relaxed) != seq) return;
            self->m_fileSearchBusy = false;
            self->m_fileSearchItems = out;
            emit self->fileSearchBusyChanged();
            emit self->fileSearchItemsChanged();
        }, Qt::QueuedConnection);
    });

    connect(worker, &QThread::finished, worker, &QObject::deleteLater);
    worker->start();
}
