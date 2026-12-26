#include "app_search_backend.h"
#include "paths_backend.h"

#include <QRegularExpression>
#include <QVariantMap>
#include <algorithm>
#include <string>

namespace {

bool isWordSep(char c) {
    return c == ' ' || c == '-' || c == '_' || c == '.' || c == '/' || c == '(' || c == ')';
}

QString extractExecBasename(const QString &execText) {
    if (execText.isEmpty()) return {};
    static const QRegularExpression wsRe(QStringLiteral("\\s+"));
    static const QRegularExpression envRe(QStringLiteral("^[A-Za-z_][A-Za-z0-9_]*="));
    const QStringList parts = execText.trimmed().split(wsRe, Qt::SkipEmptyParts);
    for (const QString &tok : parts) {
        const qsizetype slash = tok.lastIndexOf(QLatin1Char('/'));
        const QString base = (slash >= 0) ? tok.mid(slash + 1) : tok;
        if (base == QStringLiteral("env") || envRe.match(tok).hasMatch()) continue;
        QString out = base;
        out.remove(QLatin1Char('"')).remove(QLatin1Char('\''));
        return out.toLower();
    }
    return {};
}

QVariantMap makeAppResult(const QVariantMap &entry, const QString &categoryLabel) {
    QVariantMap m;
    m.insert(QStringLiteral("type"), QStringLiteral("app"));
    m.insert(QStringLiteral("category"), categoryLabel);
    m.insert(QStringLiteral("app"), entry.value(QStringLiteral("app")));
    m.insert(QStringLiteral("title"), entry.value(QStringLiteral("name")));
    m.insert(QStringLiteral("subtitle"), entry.value(QStringLiteral("subtitle")));
    m.insert(QStringLiteral("icon"), entry.value(QStringLiteral("icon")));
    m.insert(QStringLiteral("iconSource"), entry.value(QStringLiteral("iconSource")));
    m.insert(QStringLiteral("colorKey"), QStringLiteral("blue"));
    return m;
}

double scoreTokenAgainstApp(const QString &tok, const QVariantMap &item) {
    const double sName = AppSearchBackend::fuzzyScoreStatic(tok, item.value(QStringLiteral("nameLower")).toString(), true);
    const QString execL = item.value(QStringLiteral("execLower")).toString();
    const double sExec = execL.isEmpty() ? 0.0 : AppSearchBackend::fuzzyScoreStatic(tok, execL, true);
    const QString genL = item.value(QStringLiteral("genericLower")).toString();
    const double sGen = genL.isEmpty() ? 0.0 : AppSearchBackend::fuzzyScoreStatic(tok, genL, true);
    const QString kwL = item.value(QStringLiteral("keywordsLower")).toString();
    const double sKw = kwL.isEmpty() ? 0.0 : AppSearchBackend::fuzzyScoreStatic(tok, kwL, false);
    const QString cmL = item.value(QStringLiteral("commentLower")).toString();
    const double sCm = cmL.isEmpty() ? 0.0 : AppSearchBackend::fuzzyScoreStatic(tok, cmL, false);
    const QString catL = item.value(QStringLiteral("catLower")).toString();
    const double sCat = catL.isEmpty() ? 0.0 : AppSearchBackend::fuzzyScoreStatic(tok, catL, false);

    return std::max({
        sName * 1.5,
        sExec * 1.25,
        sGen * 1.05,
        sKw * 1.0,
        sCm * 0.7,
        sCat * 0.55
    });
}

} // namespace

double AppSearchBackend::fuzzyScoreView(std::string_view q, std::string_view target, bool allowScatter) {
    if (q.empty() || target.empty()) return 0.0;
    if (target == q) return 10000.0;
    if (target.rfind(q, 0) == 0) {
        return 5000.0 + (1000.0 / std::max<size_t>(1, target.size()));
    }

    std::string acronym;
    size_t wordIdx = 0;
    size_t pos = 0;
    while (pos < target.size()) {
        while (pos < target.size() && isWordSep(target[pos])) ++pos;
        if (pos >= target.size()) break;
        const size_t start = pos;
        while (pos < target.size() && !isWordSep(target[pos])) ++pos;
        const std::string_view word = target.substr(start, pos - start);
        if (word.rfind(q, 0) == 0) {
            return 3000.0 + (500.0 / static_cast<double>(wordIdx + 1));
        }
        acronym.push_back(word[0]);
        ++wordIdx;
    }

    if (q.size() >= 2) {
        if (acronym.rfind(q, 0) == 0) return 2500.0;
        if (acronym.find(q) != std::string::npos) return 2000.0;
    }

    const size_t subIdx = target.find(q);
    if (subIdx != std::string::npos) {
        return std::max(450.0, 1500.0 - static_cast<double>(subIdx * 8));
    }

    if (!allowScatter || q.size() < 2) return 0.0;

    size_t qIdx = 0;
    double score = 0.0;
    int consecutive = 0;
    int firstIdx = -1;
    int prevIdx = -1;
    for (size_t j = 0; j < target.size() && qIdx < q.size(); ++j) {
        if (target[j] == q[qIdx]) {
            if (firstIdx == -1) firstIdx = static_cast<int>(j);
            const int gap = (prevIdx == -1) ? 0 : (static_cast<int>(j) - prevIdx - 1);
            if (gap > 4) return 0.0;
            if (prevIdx != -1 && gap == 0) {
                ++consecutive;
                score += 65.0 + (consecutive * 35.0);
            } else {
                consecutive = 0;
                score += std::max(5.0, 40.0 - (gap * 12.0));
            }
            prevIdx = static_cast<int>(j);
            ++qIdx;
        }
    }
    if (qIdx != q.size()) return 0.0;

    const int span = prevIdx - firstIdx + 1;
    if (span > static_cast<int>(q.size() * 2 + 3)) return 0.0;
    return std::min(420.0, std::max(0.0, score - static_cast<double>(target.size() / 2)));
}

double AppSearchBackend::fuzzyScoreStatic(const QString &q, const QString &target, bool allowScatter) {
    if (q.isEmpty() || target.isEmpty()) return 0.0;
    const QByteArray qb = q.toUtf8();
    const QByteArray tb = target.toUtf8();
    return fuzzyScoreView(
        std::string_view(qb.constData(), static_cast<size_t>(qb.size())),
        std::string_view(tb.constData(), static_cast<size_t>(tb.size())),
        allowScatter
    );
}

double AppSearchBackend::calculateFuzzyScore(const QString &q, const QString &target, bool allowScatter) const {
    return fuzzyScoreStatic(q, target, allowScatter);
}

QVariantList AppSearchBackend::indexApplications(const QVariantList &apps, const QJSValue &iconPathFn, const QString &homeDir) const {
    QVariantList indexed;
    indexed.reserve(apps.size());
    for (const QVariant &v : apps) {
        QObject *app = v.value<QObject *>();
        if (!app) continue;
        if (app->property("noDisplay").toBool()) continue;
        const QString name = app->property("name").toString();
        if (name.isEmpty()) continue;

        QString execText = app->property("execString").toString();
        if (execText.isEmpty()) {
            const QStringList cmd = app->property("command").toStringList();
            if (!cmd.isEmpty()) execText = cmd.join(QLatin1Char(' '));
        }
        const QString genericName = app->property("genericName").toString();
        const QString keywords = app->property("keywords").toStringList().join(QLatin1Char(' '));
        const QString comment = app->property("comment").toString();
        const QString cats = app->property("categories").toStringList().join(QLatin1Char(' '));
        const QString icon = app->property("icon").toString();
        const QString iconSource = icon.isEmpty() ? QString() : PathsBackend::resolveIconStatic(icon, iconPathFn, homeDir);

        const QString id = app->property("id").toString();
        QVariantMap entry;
        entry.insert(QStringLiteral("app"), v);
        entry.insert(QStringLiteral("id"), id.isEmpty() ? name : id);
        entry.insert(QStringLiteral("name"), name);
        entry.insert(QStringLiteral("nameLower"), name.toLower());
        entry.insert(QStringLiteral("execLower"), extractExecBasename(execText));
        entry.insert(QStringLiteral("genericLower"), genericName.toLower());
        entry.insert(QStringLiteral("keywordsLower"), keywords.toLower());
        entry.insert(QStringLiteral("commentLower"), comment.toLower());
        entry.insert(QStringLiteral("catLower"), cats.toLower());
        entry.insert(QStringLiteral("subtitle"), !comment.isEmpty() ? comment : (!genericName.isEmpty() ? genericName : (!execText.isEmpty() ? execText : QStringLiteral("Application"))));
        entry.insert(QStringLiteral("icon"), icon);
        entry.insert(QStringLiteral("iconSource"), iconSource);
        indexed.append(entry);
    }
    return indexed;
}

QVariantList AppSearchBackend::buildDefaultApps(const QVariantList &indexedApps, const QString &categoryLabel) const {
    if (indexedApps.isEmpty()) return {};
    QVariantList sorted = indexedApps;
    std::sort(sorted.begin(), sorted.end(), [](const QVariant &a, const QVariant &b) {
        const QString na = a.toMap().value(QStringLiteral("name")).toString();
        const QString nb = b.toMap().value(QStringLiteral("name")).toString();
        return na.localeAwareCompare(nb) < 0;
    });

    QVariantList out;
    out.reserve(sorted.size());
    for (const QVariant &v : sorted) {
        out.append(makeAppResult(v.toMap(), categoryLabel));
    }
    return out;
}

QVariantList AppSearchBackend::searchStatic(const QString &query, const QVariantList &indexedApps, int maxResults, const QString &categoryLabel) {
    const QString q = query.trimmed().toLower();
    if (q.isEmpty() || indexedApps.isEmpty()) return {};
    static const QRegularExpression wsRe(QStringLiteral("\\s+"));
    const QStringList tokens = q.split(wsRe, Qt::SkipEmptyParts);
    if (tokens.isEmpty()) return {};

    const int limit = maxResults > 0 ? maxResults : 20;
    const double minThreshold = (q.size() == 1) ? 40.0 : 60.0;

    struct Scored {
        qsizetype idx;
        QString name;
        double score;
    };
    std::vector<Scored> scored;
    scored.reserve(static_cast<size_t>(indexedApps.size()));
    for (qsizetype i = 0; i < indexedApps.size(); ++i) {
        const QVariantMap item = indexedApps.at(i).toMap();
        double baseScore = 0.0;
        if (tokens.size() == 1) {
            baseScore = scoreTokenAgainstApp(tokens[0], item);
        } else {
            double tokenSum = 0.0;
            bool allMatched = true;
            qsizetype lastPos = 0;
            bool inOrder = true;
            const QString nameLower = item.value(QStringLiteral("nameLower")).toString();
            for (const QString &tok : tokens) {
                const double ts = scoreTokenAgainstApp(tok, item);
                if (ts <= minThreshold) {
                    allMatched = false;
                    break;
                }
                tokenSum += ts;
                const qsizetype pos = nameLower.indexOf(tok, lastPos);
                if (pos < 0) inOrder = false;
                else lastPos = pos + tok.size();
            }
            if (!allMatched) continue;
            baseScore = tokenSum / static_cast<double>(tokens.size());
            if (nameLower.contains(q)) baseScore += 1200.0;
            else if (inOrder) baseScore += 450.0;
        }
        if (baseScore > minThreshold) {
            scored.push_back({i, item.value(QStringLiteral("name")).toString(), baseScore});
        }
    }

    std::sort(scored.begin(), scored.end(), [](const Scored &a, const Scored &b) {
        if (a.score != b.score) return a.score > b.score;
        return a.name.localeAwareCompare(b.name) < 0;
    });

    QVariantList results;
    const size_t count = std::min<size_t>(scored.size(), static_cast<size_t>(limit));
    results.reserve(static_cast<qsizetype>(count));
    for (size_t i = 0; i < count; ++i) {
        results.append(makeAppResult(indexedApps.at(scored[i].idx).toMap(), categoryLabel));
    }
    return results;
}

QVariantList AppSearchBackend::searchIndexedApps(const QString &query, const QVariantList &indexedApps, int maxResults, const QString &categoryLabel) const {
    return searchStatic(query, indexedApps, maxResults, categoryLabel);
}
