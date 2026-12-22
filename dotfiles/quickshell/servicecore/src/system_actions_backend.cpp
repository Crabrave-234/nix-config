#include "system_actions_backend.h"

#include <QRegularExpression>
#include <QVariantMap>
#include <array>
#include <string_view>

namespace {

struct VerbDef {
    std::initializer_list<const char *> prefixes;
    std::initializer_list<const char *> keywords;
    const char *title;
    const char *sub;
    const char *icon;
    const char *colorKey;
    const char *serviceAction;
};

const std::array<VerbDef, 9> kVerbs = {{
    {{":r", ":reboot"}, {"reboot", "restart"}, "Reboot", "Restart your system", "restart_alt", "yellow", "reboot"},
    {{":p", ":power"}, {"shutdown", "poweroff", "power off"}, "Power Off", "Shut down system", "power_settings_new", "red", "poweroff"},
    {{":s", ":suspend"}, {"suspend", "sleep"}, "Suspend", "Put system to sleep", "bedtime", "sapphire", "suspend"},
    {{":l", ":lock"}, {"lock", "screenlock", "lockscreen"}, "Lock", "Lock current session", "lock", "peach", "lock"},
    {{":e", ":logout", ":exit"}, {"logout", "log out", "exit", "sign out"}, "Log Out", "Exit Hyprland", "logout", "maroon", "exit"},
    {{":m", ":mute"}, {"mute", "unmute", "audio mute"}, "Mute", "Mute or unmute default output", "volume_off", "mauve", "toggleMute"},
    {{":sink"}, {"switch audio", "audio sink", "sound output", "speaker", "headphones"}, "Switch Audio Output", "Switch current audio output", "media_output", "mauve", "cycleAudioSink"},
    {{":player"}, {"switch player", "media player", "music source"}, "Switch Current Media Player", "Switch media playback session", "music_note", "blue", "cycleMediaSource"},
    {{":wall"}, {"random wallpaper", "next wallpaper"}, "Random Wallpaper", "Changes to random wallpaper", "shuffle", "yellow", "nextWallpaper"},
}};

int matchBareVerb(const QString &q, const VerbDef &v) {
    const QString titleLower = QString::fromLatin1(v.title).toLower();
    if (titleLower == q) return 3;
    for (const char *p : v.prefixes) {
        const QString bare = QString::fromLatin1(p).mid(1);
        if (bare == q) return 3;
        if (q.size() >= 2 && bare.startsWith(q)) return 2;
    }
    const QStringList words = titleLower.split(QLatin1Char(' '), Qt::SkipEmptyParts);
    for (int w = 0; w < words.size(); ++w) {
        if (words[w].startsWith(q)) return w == 0 ? 3 : 2;
    }
    for (const char *kw : v.keywords) {
        const QString k = QString::fromLatin1(kw);
        if (k == q) return 3;
        if (k.startsWith(q)) return 2;
        if (q.size() >= 3 && k.contains(q)) return 1;
    }
    return 0;
}

} // namespace

QVariant SystemActionsBackend::evalHexStatic(const QString &query, const QString &categoryLabel) {
    if (query.isEmpty()) return {};
    static const QRegularExpression re(QStringLiteral("^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$"));
    const QRegularExpressionMatch m = re.match(query.trimmed());
    if (!m.hasMatch()) return {};

    QString digits = m.captured(1);
    QString hex = (digits.size() == 3)
        ? (QStringLiteral("#") + digits[0] + digits[0] + digits[1] + digits[1] + digits[2] + digits[2])
        : (QStringLiteral("#") + digits);

    QVariantMap item;
    item.insert(QStringLiteral("type"), QStringLiteral("copy"));
    item.insert(QStringLiteral("category"), categoryLabel.isEmpty() ? QStringLiteral("COLOR") : categoryLabel);
    item.insert(QStringLiteral("text"), hex.toUpper());
    item.insert(QStringLiteral("title"), hex.toUpper());
    item.insert(QStringLiteral("subtitle"), QStringLiteral("HEX Color Swatch • Press Enter to Copy"));
    item.insert(QStringLiteral("iconChar"), QStringLiteral("palette"));
    item.insert(QStringLiteral("fixedIconColor"), hex);
    item.insert(QStringLiteral("colorKey"), QStringLiteral("sapphire"));
    item.insert(QStringLiteral("badge"), QStringLiteral("COLOR"));
    return QVariantList{item};
}

QVariantList SystemActionsBackend::evalVerbsStatic(const QString &query, const QString &categoryLabel) {
    if (query.isEmpty()) return {};
    const QString q = query.trimmed().toLower();
    const bool isColonCmd = q.startsWith(QLatin1Char(':'));
    if (!isColonCmd && q.size() < 2) return {};

    const QString cat = categoryLabel.isEmpty() ? QStringLiteral("POWER & SYSTEM") : categoryLabel;
    const QString badge = isColonCmd ? QStringLiteral("COMMAND") : QStringLiteral("SYSTEM");

    QVariantList buckets[3];
    for (const auto &v : kVerbs) {
        int tier = 0;
        if (isColonCmd) {
            if (q == QStringLiteral(":")) {
                tier = 2;
            } else {
                for (const char *p : v.prefixes) {
                    const QString pref = QString::fromLatin1(p);
                    if (pref == q) { tier = 3; break; }
                    if (pref.startsWith(q) || pref.contains(q)) tier = std::max(tier, 2);
                }
                if (tier == 0 && q.size() > 1) {
                    tier = matchBareVerb(q.mid(1), v);
                }
            }
        } else {
            tier = matchBareVerb(q, v);
        }

        if (tier > 0) {
            QVariantMap m;
            m.insert(QStringLiteral("type"), QStringLiteral("action"));
            m.insert(QStringLiteral("category"), cat);
            m.insert(QStringLiteral("argv"), QVariant());
            m.insert(QStringLiteral("serviceAction"), QString::fromLatin1(v.serviceAction));
            m.insert(QStringLiteral("title"), QString::fromLatin1(v.title));
            m.insert(QStringLiteral("subtitle"), QString::fromLatin1(v.sub));
            m.insert(QStringLiteral("iconChar"), QString::fromLatin1(v.icon));
            m.insert(QStringLiteral("colorKey"), QString::fromLatin1(v.colorKey));
            m.insert(QStringLiteral("badge"), badge);
            buckets[3 - tier].append(m);
        }
    }

    QVariantList out;
    out.reserve(buckets[0].size() + buckets[1].size() + buckets[2].size());
    out.append(buckets[0]);
    out.append(buckets[1]);
    out.append(buckets[2]);
    return out;
}

QVariant SystemActionsBackend::evaluateHexColor(const QString &query, const QString &categoryLabel) const {
    return evalHexStatic(query, categoryLabel);
}

QVariantList SystemActionsBackend::evaluateSystemVerbs(const QString &query, const QString &categoryLabel) const {
    return evalVerbsStatic(query, categoryLabel);
}
