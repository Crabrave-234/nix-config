#include "status_icons_backend.h"

#include <cmath>
#include <string_view>

QString StatusIconsBackend::batterySymbol(bool isPluggedIn, bool isCharging, int pct) const {
    if (isPluggedIn || isCharging) return QStringLiteral("battery_android_frame_bolt");
    if (pct >= 95) return QStringLiteral("battery_android_frame_full");
    if (pct >= 85) return QStringLiteral("battery_android_frame_6");
    if (pct >= 70) return QStringLiteral("battery_android_frame_5");
    if (pct >= 55) return QStringLiteral("battery_android_frame_4");
    if (pct >= 40) return QStringLiteral("battery_android_frame_3");
    if (pct >= 25) return QStringLiteral("battery_android_frame_2");
    if (pct >= 10) return QStringLiteral("battery_android_frame_1");
    return QStringLiteral("battery_android_frame_0");
}

QString StatusIconsBackend::bluetoothBatterySymbol(int pct) const {
    if (pct < 0) return QStringLiteral("battery_full");
    return batterySymbol(false, false, pct);
}

QString StatusIconsBackend::volumeSymbol(bool muted, double volume) const {
    if (muted) return QStringLiteral("volume_off");
    const long long vol = std::llround(volume * 100.0);
    if (vol >= 50) return QStringLiteral("volume_up");
    if (vol > 0) return QStringLiteral("volume_down");
    return QStringLiteral("volume_mute");
}

QString StatusIconsBackend::networkSymbol(const QString &netType, bool netPowered, const QString &netLabel) const {
    if (netType == QStringLiteral("ethernet")) return QStringLiteral("lan");
    if (netType == QStringLiteral("usb")) return QStringLiteral("usb");
    if (!netPowered) return QStringLiteral("wifi_off");
    if (netType == QStringLiteral("wifi")) {
        return netLabel == QStringLiteral("Disconnected") ? QStringLiteral("wifi_find") : QStringLiteral("wifi");
    }
    return QStringLiteral("wifi_off");
}

QString StatusIconsBackend::brightnessSymbol(int pct) const {
    if (pct >= 70) return QStringLiteral("brightness_high");
    if (pct >= 30) return QStringLiteral("brightness_medium");
    return QStringLiteral("brightness_low");
}

QString StatusIconsBackend::appFallbackSymbol(const QString &appName, const QString &defaultSymbol) const {
    const QString fallback = defaultSymbol.isEmpty() ? QStringLiteral("notifications") : defaultSymbol;
    if (appName.isEmpty()) return fallback;
    const QString nameL = appName.toLower();
    if (nameL.contains(QStringLiteral("screenshot")) || nameL.contains(QStringLiteral("hyprshot"))) return QStringLiteral("wallpaper");
    if (nameL.contains(QStringLiteral("thunar")) || nameL.contains(QStringLiteral("file"))) return QStringLiteral("folder");
    if (nameL.contains(QStringLiteral("firefox")) || nameL.contains(QStringLiteral("browser")) || nameL.contains(QStringLiteral("chrome"))) return QStringLiteral("public");
    if (nameL.contains(QStringLiteral("discord")) || nameL.contains(QStringLiteral("telegram"))) return QStringLiteral("chat");
    if (nameL.contains(QStringLiteral("spotify")) || nameL.contains(QStringLiteral("music"))) return QStringLiteral("music_note");
    if (nameL.contains(QStringLiteral("term")) || nameL.contains(QStringLiteral("kitty"))) return QStringLiteral("terminal");
    return fallback;
}

QVariantMap StatusIconsBackend::fileStyleForExtStatic(std::string_view extLower) {
    static constexpr struct {
        std::string_view ext;
        const char *icon;
        const char *color;
    } kStyles[] = {
        {"png", "image", "peach"}, {"jpg", "image", "peach"}, {"jpeg", "image", "peach"},
        {"webp", "image", "peach"}, {"gif", "image", "peach"}, {"svg", "image", "peach"},
        {"mp3", "audio_file", "mauve"}, {"flac", "audio_file", "mauve"}, {"wav", "audio_file", "mauve"},
        {"m4a", "audio_file", "mauve"}, {"ogg", "audio_file", "mauve"},
        {"mp4", "movie", "red"}, {"mkv", "movie", "red"}, {"webm", "movie", "red"}, {"avi", "movie", "red"},
        {"pdf", "picture_as_pdf", "maroon"}, {"epub", "picture_as_pdf", "maroon"},
        {"js", "code", "blue"}, {"ts", "code", "blue"}, {"lua", "code", "blue"}, {"py", "code", "blue"},
        {"rs", "code", "blue"}, {"go", "code", "blue"}, {"java", "code", "blue"}, {"c", "code", "blue"},
        {"cpp", "code", "blue"}, {"h", "code", "blue"}, {"qml", "code", "blue"}, {"json", "code", "blue"},
        {"sh", "code", "blue"},
        {"zip", "folder_zip", "yellow"}, {"tar", "folder_zip", "yellow"}, {"gz", "folder_zip", "yellow"},
        {"zst", "folder_zip", "yellow"}, {"7z", "folder_zip", "yellow"}, {"rar", "folder_zip", "yellow"},
    };
    QVariantMap out;
    for (const auto &s : kStyles) {
        if (s.ext == extLower) {
            out.insert(QStringLiteral("icon"), QString::fromLatin1(s.icon));
            out.insert(QStringLiteral("colorKey"), QString::fromLatin1(s.color));
            return out;
        }
    }
    out.insert(QStringLiteral("icon"), QStringLiteral("description"));
    out.insert(QStringLiteral("colorKey"), QStringLiteral("fg"));
    return out;
}

QVariantMap StatusIconsBackend::fileStyleForExt(const QString &ext) const {
    const QByteArray keyBytes = ext.toLower().toUtf8();
    return fileStyleForExtStatic(std::string_view(keyBytes.constData(), static_cast<size_t>(keyBytes.size())));
}
