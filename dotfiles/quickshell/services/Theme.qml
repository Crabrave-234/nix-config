pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import servicecore 1.0

Singleton {
    id: root

    readonly property string homeDir: Paths.resolveHomeDir(Quickshell.env("HOME"), Quickshell.env("USER"))
    readonly property string configDir: homeDir + "/.config"
    readonly property string cacheDir: homeDir + "/.cache"
    readonly property string wallpapersDir: homeDir + "/Pictures/Wallpapers"
    readonly property string matugenTokensPath: cacheDir + "/quickshell/matugen_tokens.json"

    property string fontNumber: "Inter Medium"
    property string fontSymbol: "Material Symbols Rounded"
    property string fontDisplay: "Poppins"
    property string fontClock: "Inter Display"
    property string fontEmoji: "Noto Color Emoji"
    property string fontOsd: "Rubik"

    property color bg: "#11111b"
    property color mantle: "#181825"
    property color surface0: "#1e1e2e"
    property color surface1: "#313244"
    property color surface2: "#45475a"

    property color fg: "#cdd6f4"
    property color subtext1: "#bac2de"
    property color subtext0: "#a6adc8"
    property color overlay1: "#7f849c"

    property color blue: "#89b4fa"
    property color sapphire: "#74c7ec"
    property color teal: "#94e2d5"
    property color green: "#a6e3a1"
    property color yellow: "#f9e2af"
    property color peach: "#fab387"
    property color red: "#f38ba8"
    property color maroon: "#eba0ac"
    property color mauve: "#cba6f7"
    property color lavender: "#b4befe"

    readonly property color transparent: "#00000000"

    property string currentWallpaper: ""
    readonly property string currentWallpaperUrl: Paths.toFileUrl(currentWallpaper)

    readonly property var _colorKeys: ({
            bg: true,
            mantle: true,
            surface0: true,
            surface1: true,
            surface2: true,
            fg: true,
            subtext1: true,
            subtext0: true,
            overlay1: true,
            blue: true,
            sapphire: true,
            teal: true,
            green: true,
            yellow: true,
            peach: true,
            red: true,
            maroon: true,
            mauve: true,
            lavender: true
        })

    function colorForKey(key, fallback) {
        return (key && _colorKeys[key] && root[key] !== undefined) ? root[key] : (fallback !== undefined ? fallback : root.blue);
    }

    function _applyTokens(tokens) {
        if (!tokens)
            return;
        if (tokens.wallpaper)
            root.currentWallpaper = tokens.wallpaper;
        for (const k in tokens) {
            if (root._colorKeys[k] && tokens[k]) {
                root[k] = tokens[k];
            }
        }
    }

    Binding {
        target: ThemeTokenBackend
        property: "path"
        value: root.matugenTokensPath
    }

    Connections {
        target: ThemeTokenBackend
        function onTokensChanged() {
            root._applyTokens(ThemeTokenBackend.tokens);
        }
    }

    Component.onCompleted: root._applyTokens(ThemeTokenBackend.tokens)

    function applyWallpaper(path) {
        const clean = Paths.normalizeFilePath(path, root.homeDir, root.wallpapersDir);
        if (!clean)
            return;
        root.currentWallpaper = clean;
        matugenProc.exec(["matugen", "image", clean, "-m", "dark", "-t", "scheme-content", "--contrast", "0", "--source-color-index", "0"]);
    }

    function nextWallpaper() {
        if (!nextWallpaperProc.running)
            nextWallpaperProc.running = true;
    }

    Process {
        id: matugenProc
        stderr: SplitParser {
            onRead: data => console.warn("[Theme] matugen:", data)
        }
    }

    Process {
        id: nextWallpaperProc
        command: ["sh", "-c", "find -L \"$1\" -maxdepth 1 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.gif' -o -iname '*.bmp' -o -iname '*.avif' \\) | shuf -n 1", "sh", root.wallpapersDir]
        stdout: SplitParser {
            onRead: data => {
                const chosen = data.trim();
                if (!chosen)
                    return;
                root.applyWallpaper(chosen);
                const base = chosen.substring(chosen.lastIndexOf("/") + 1).replace(/\.[^/.]+$/, "");
                const title = base.replace(/[-_]/g, " ").replace(/^\w/, c => c.toUpperCase());
                Toast.showSystemToast("wallpaper", "connected", title, "Current Wallpaper", -1);
            }
        }
    }
}
