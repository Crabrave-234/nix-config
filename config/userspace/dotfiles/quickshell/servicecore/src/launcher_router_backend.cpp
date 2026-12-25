#include "launcher_router_backend.h"
#include "app_search_backend.h"
#include "calculator_backend.h"
#include "system_actions_backend.h"

#include <QRegularExpression>
#include <QVariantList>

namespace {

QVariantList filterClipboardItems(const QVariantList &items, const QString &filterQ, int limit, const QString &categoryLabel) {
    QVariantList out;
    for (const QVariant &v : items) {
        const QVariantMap entry = v.toMap();
        const QString title = entry.value(QStringLiteral("title")).toString();
        const bool isBinary = entry.value(QStringLiteral("isBinary")).toBool();
        if (filterQ.isEmpty() || (!isBinary && title.toLower().contains(filterQ))) {
            QVariantMap m;
            m.insert(QStringLiteral("type"), QStringLiteral("clipboard"));
            m.insert(QStringLiteral("category"), categoryLabel);
            m.insert(QStringLiteral("id"), entry.value(QStringLiteral("id")));
            m.insert(QStringLiteral("title"), title);
            m.insert(QStringLiteral("subtitle"), entry.value(QStringLiteral("subtitle")));
            m.insert(QStringLiteral("isBinary"), isBinary);
            m.insert(QStringLiteral("iconChar"), entry.value(QStringLiteral("iconChar")));
            m.insert(QStringLiteral("colorKey"), entry.value(QStringLiteral("colorKey")));
            m.insert(QStringLiteral("badge"), entry.value(QStringLiteral("badge")));
            out.append(m);
            if (limit > 0 && out.size() >= limit) break;
        }
    }
    return out;
}

QVariantMap makeResult(const QString &icon, const QString &colorKey, const QString &badge, const QVariantList &results) {
    QVariantMap out;
    out.insert(QStringLiteral("icon"), icon);
    out.insert(QStringLiteral("iconColorKey"), colorKey);
    out.insert(QStringLiteral("badge"), badge);
    out.insert(QStringLiteral("results"), results);
    return out;
}

} // namespace

QVariantMap LauncherRouterBackend::routeQuery(const QString &rawQuery, const QVariantMap &ctx) const {
    const QString q = rawQuery.trimmed();
    const QString qLower = q.toLower();

    if (q.isEmpty()) {
        QVariantList results = ctx.value(QStringLiteral("defaultApps")).toList();
        results.append(SystemActionsBackend::evalVerbsStatic(QStringLiteral(":"), QStringLiteral("POWER & SYSTEM")));
        return makeResult(QStringLiteral("search"), QStringLiteral("blue"), QStringLiteral("APPS"), results);
    }

    if (q.startsWith(QLatin1Char('>'))) {
        const QString cmdText = q.mid(1).trimmed();
        QVariantList cmdResults;
        if (!cmdText.isEmpty()) {
            QVariantMap m;
            m.insert(QStringLiteral("type"), QStringLiteral("cmd"));
            m.insert(QStringLiteral("category"), QStringLiteral("TERMINAL"));
            m.insert(QStringLiteral("cmd"), cmdText);
            m.insert(QStringLiteral("title"), QStringLiteral("Run: ") + cmdText);
            m.insert(QStringLiteral("subtitle"), QStringLiteral("Execute command inside Kitty terminal"));
            m.insert(QStringLiteral("iconChar"), QStringLiteral("terminal"));
            m.insert(QStringLiteral("colorKey"), QStringLiteral("green"));
            m.insert(QStringLiteral("badge"), QStringLiteral("TERMINAL"));
            cmdResults.append(m);
        }
        return makeResult(QStringLiteral("terminal"), QStringLiteral("green"), QStringLiteral("TERMINAL"), cmdResults);
    }

    if (qLower == QStringLiteral("cb") || qLower == QStringLiteral("clip")
        || qLower.startsWith(QStringLiteral("cb ")) || qLower.startsWith(QStringLiteral("clip "))) {
        static const QRegularExpression cbRe(QStringLiteral("^(cb|clip)\\s*"));
        const QString clipQ = QString(qLower).remove(cbRe).trimmed();
        QVariantList rClips = filterClipboardItems(ctx.value(QStringLiteral("clipboardItems")).toList(), clipQ, 30, QStringLiteral("CLIPBOARD"));
        if (rClips.isEmpty()) {
            const bool loaded = ctx.value(QStringLiteral("clipboardLoaded")).toBool();
            QVariantMap info;
            info.insert(QStringLiteral("type"), QStringLiteral("info"));
            info.insert(QStringLiteral("category"), QStringLiteral("CLIPBOARD"));
            info.insert(QStringLiteral("title"), !clipQ.isEmpty() ? QStringLiteral("No matching clipboard entries")
                : (loaded ? QStringLiteral("No clipboard items found") : QStringLiteral("Loading clipboard history...")));
            info.insert(QStringLiteral("subtitle"), QStringLiteral("Copy text or images to populate cliphist history"));
            info.insert(QStringLiteral("iconChar"), QStringLiteral("content_paste"));
            info.insert(QStringLiteral("colorKey"), QStringLiteral("overlay1"));
            info.insert(QStringLiteral("badge"), QStringLiteral("CLIPBOARD"));
            rClips.append(info);
        }
        return makeResult(QStringLiteral("content_paste"), QStringLiteral("teal"), QStringLiteral("CLIPBOARD"), rClips);
    }

    if (qLower.startsWith(QStringLiteral("f ")) || q == QStringLiteral("f") || q.startsWith(QLatin1Char('@'))) {
        const QString fileQ = q.startsWith(QLatin1Char('@')) ? q.mid(1).trimmed() : (q.size() > 1 ? q.mid(2).trimmed() : QString());
        const QVariantList fileItems = ctx.value(QStringLiteral("fileSearchItems")).toList();
        const bool busy = ctx.value(QStringLiteral("fileSearchBusy")).toBool();
        QVariantList fileRes;
        if (fileQ.size() < 2) {
            QVariantMap info;
            info.insert(QStringLiteral("type"), QStringLiteral("info"));
            info.insert(QStringLiteral("category"), QStringLiteral("FILES"));
            info.insert(QStringLiteral("title"), QStringLiteral("Type at least 2 characters to search files"));
            info.insert(QStringLiteral("subtitle"), QStringLiteral("Searches files under ~ up to depth 4"));
            info.insert(QStringLiteral("iconChar"), QStringLiteral("folder"));
            info.insert(QStringLiteral("colorKey"), QStringLiteral("peach"));
            info.insert(QStringLiteral("badge"), QStringLiteral("FILES"));
            fileRes.append(info);
        } else if (!fileItems.isEmpty()) {
            fileRes.reserve(fileItems.size());
            for (const QVariant &v : fileItems) {
                QVariantMap m = v.toMap();
                m.insert(QStringLiteral("category"), QStringLiteral("FILES"));
                fileRes.append(m);
            }
        } else if (busy) {
            QVariantMap info;
            info.insert(QStringLiteral("type"), QStringLiteral("info"));
            info.insert(QStringLiteral("category"), QStringLiteral("FILES"));
            info.insert(QStringLiteral("title"), QStringLiteral("Searching files..."));
            info.insert(QStringLiteral("subtitle"), QStringLiteral("Scanning ~ for '") + fileQ + QStringLiteral("'"));
            info.insert(QStringLiteral("iconChar"), QStringLiteral("hourglass_empty"));
            info.insert(QStringLiteral("colorKey"), QStringLiteral("peach"));
            info.insert(QStringLiteral("badge"), QStringLiteral("FILES"));
            fileRes.append(info);
        }
        return makeResult(QStringLiteral("folder"), QStringLiteral("peach"), QStringLiteral("FILES"), fileRes);
    }

    if (qLower.startsWith(QStringLiteral("::")) || qLower.startsWith(QStringLiteral("emoji ")) || qLower == QStringLiteral("emoji")) {
        return makeResult(QStringLiteral("mood"), QStringLiteral("yellow"), QStringLiteral("EMOJI"), ctx.value(QStringLiteral("emojiItems")).toList());
    }

    if (q.startsWith(QLatin1Char(':'))) {
        return makeResult(QStringLiteral("power_settings_new"), QStringLiteral("red"), QStringLiteral("POWER"),
            SystemActionsBackend::evalVerbsStatic(q, QStringLiteral("POWER & SYSTEM")));
    }

    QVariantList combined;

    const QVariant hexRes = SystemActionsBackend::evalHexStatic(q, QStringLiteral("TOOLS"));
    const bool hasHex = hexRes.isValid() && !hexRes.isNull();
    if (hasHex) combined.append(hexRes.toList());

    const QVariant mathRes = CalculatorBackend::evalMathStatic(q);
    const bool hasMath = mathRes.isValid() && !mathRes.isNull();
    QVariant convRes;
    bool hasConv = false;
    if (hasMath) {
        const QVariantMap mr = mathRes.toMap();
        QVariantMap m;
        m.insert(QStringLiteral("type"), QStringLiteral("calc"));
        m.insert(QStringLiteral("category"), QStringLiteral("CALCULATOR"));
        m.insert(QStringLiteral("result"), mr.value(QStringLiteral("result")));
        m.insert(QStringLiteral("title"), mr.value(QStringLiteral("result")));
        m.insert(QStringLiteral("subtitle"), QStringLiteral("= ") + mr.value(QStringLiteral("expression")).toString() + QStringLiteral(" • Press Enter to Copy"));
        m.insert(QStringLiteral("iconChar"), QStringLiteral("calculate"));
        m.insert(QStringLiteral("colorKey"), QStringLiteral("mauve"));
        m.insert(QStringLiteral("badge"), QStringLiteral("CALCULATION"));
        combined.append(m);
    } else {
        convRes = CalculatorBackend::evalConversionStatic(q);
        hasConv = convRes.isValid() && !convRes.isNull();
        if (hasConv) {
            const QVariantMap cr = convRes.toMap();
            QVariantMap m;
            m.insert(QStringLiteral("type"), QStringLiteral("copy"));
            m.insert(QStringLiteral("category"), QStringLiteral("CALCULATOR"));
            m.insert(QStringLiteral("text"), cr.value(QStringLiteral("result")));
            m.insert(QStringLiteral("title"), cr.value(QStringLiteral("title")));
            m.insert(QStringLiteral("subtitle"), cr.value(QStringLiteral("subtitle")).toString() + QStringLiteral(" • Press Enter to Copy"));
            m.insert(QStringLiteral("iconChar"), QStringLiteral("swap_calls"));
            m.insert(QStringLiteral("colorKey"), QStringLiteral("teal"));
            m.insert(QStringLiteral("badge"), cr.value(QStringLiteral("badge")));
            combined.append(m);
        }
    }

    static const QRegularExpression alphaOnly(QStringLiteral("^[a-zA-Z]+$"));
    const bool isPureCalcOrHex = hasHex || ((hasMath || hasConv) && !alphaOnly.match(q).hasMatch());
    if (!isPureCalcOrHex) {
        const QVariantList apps = AppSearchBackend::searchStatic(q, ctx.value(QStringLiteral("indexedApps")).toList(), 8, QStringLiteral("APPLICATIONS"));
        if (!apps.isEmpty()) combined.append(apps);
        const QVariantList sys = SystemActionsBackend::evalVerbsStatic(q, QStringLiteral("POWER & SYSTEM"));
        for (qsizetype i = 0; i < std::min<qsizetype>(sys.size(), 5); ++i) {
            combined.append(sys[i]);
        }
    }

    QString primaryIcon = QStringLiteral("search");
    QString primaryColor = QStringLiteral("blue");
    QString primaryBadge = QStringLiteral("ALL");
    if (hasHex) {
        primaryIcon = QStringLiteral("tag");
        primaryColor = QStringLiteral("sapphire");
        primaryBadge = QStringLiteral("DEV TOOL");
    } else if (hasMath) {
        primaryIcon = QStringLiteral("calculate");
        primaryColor = QStringLiteral("mauve");
        primaryBadge = QStringLiteral("CALC");
    } else if (!combined.isEmpty() && combined[0].toMap().value(QStringLiteral("category")).toString() == QStringLiteral("POWER & SYSTEM")) {
        primaryIcon = QStringLiteral("settings");
        primaryColor = QStringLiteral("red");
        primaryBadge = QStringLiteral("SYSTEM");
    }

    return makeResult(primaryIcon, primaryColor, primaryBadge, combined);
}
