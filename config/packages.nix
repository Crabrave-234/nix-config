{ config, pkgs, m3shapes, antigravity-nix, ... }:

let
  servicecore = pkgs.stdenv.mkDerivation {
    pname = "servicecore";
    version = "1.0";
    src = ./userspace/dotfiles/quickshell/servicecore;
    nativeBuildInputs = with pkgs; [
      cmake
      ninja
      pkg-config
    ];
    buildInputs = with pkgs; [
      qt6.qtbase
      qt6.qtdeclarative
      udev
    ];
    dontWrapQtApps = true;
    postInstall = ''
      mkdir -p $out/lib/qt-6/qml
      mv $out/servicecore $out/lib/qt-6/qml/servicecore
    '';
  };
  niri-display-tweaks = pkgs.stdenv.mkDerivation {
    pname = "niri-display-tweaks";
    version = "1.0";
    src = ./userspace/dotfiles/niri/niri-display-tweaks;
    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [ pkgs.wayland ];
    buildPhase = ''
      $CC -Os -std=c11 -Wall -Wextra -Werror \
        -flto -ffunction-sections -fdata-sections -fno-asynchronous-unwind-tables \
        corners.c \
        protocols/wlr-layer-shell-unstable-v1-protocol.c \
        protocols/xdg-shell-protocol.c \
        -Iprotocols \
        $(pkg-config --cflags --libs wayland-client) -lm \
        -Wl,--gc-sections -s \
        -o niri-display-tweaks
    '';
    installPhase = ''
      mkdir -p $out/bin
      cp niri-display-tweaks $out/bin/
    '';
  };
  qs-vk-igpu = pkgs.stdenv.mkDerivation {
    pname = "qs-vk-igpu";
    version = "1.0";
    dontUnpack = true;
    src = pkgs.writeText "qs-vk-igpu.c" ''
      #define _GNU_SOURCE
      #include <dlfcn.h>
      #include <errno.h>
      #include <fcntl.h>
      #include <limits.h>
      #include <stdarg.h>
      #include <stdbool.h>
      #include <stdio.h>
      #include <stdlib.h>
      #include <string.h>
      #include <unistd.h>

      static bool is_quickshell_proc(void) {
        static int cached = -1;
        if (cached >= 0) return cached != 0;
        char exe[PATH_MAX];
        ssize_t n = readlink("/proc/self/exe", exe, sizeof(exe) - 1);
        if (n <= 0) return (cached = 0) != 0;
        exe[n] = '\0';
        const char *base = strrchr(exe, '/');
        base = base ? base + 1 : exe;
        cached = (strcmp(base, "quickshell") == 0 || strcmp(base, ".quickshell-wrapped") == 0) ? 1 : 0;
        return cached != 0;
      }

      static bool is_hidden_dri(int dirfd, const char *path) {
        if (!path || !is_quickshell_proc()) return false;
        const char *deny_pci = getenv("QS_VK_DENY_PCI");
        if (!deny_pci || !*deny_pci) return false;

        const char *name = NULL;
        if (strncmp(path, "/dev/dri/", 9) == 0) {
          name = path + 9;
        } else if (path[0] != '/' && dirfd >= 0 && dirfd != AT_FDCWD) {
          char fdlink[64], dirpath[PATH_MAX];
          snprintf(fdlink, sizeof(fdlink), "/proc/self/fd/%d", dirfd);
          ssize_t m = readlink(fdlink, dirpath, sizeof(dirpath) - 1);
          if (m > 0) {
            dirpath[m] = '\0';
            if (strcmp(dirpath, "/dev/dri") == 0) name = path;
          }
        }
        if (!name || strchr(name, '/') != NULL) return false;
        if (strncmp(name, "card", 4) != 0 && strncmp(name, "renderD", 7) != 0) return false;

        char syslink[PATH_MAX], resolved[PATH_MAX];
        snprintf(syslink, sizeof(syslink), "/sys/class/drm/%s/device", name);
        ssize_t n = readlink(syslink, resolved, sizeof(resolved) - 1);
        if (n <= 0) return false;
        resolved[n] = '\0';
        const char *pci = strrchr(resolved, '/');
        pci = pci ? pci + 1 : resolved;
        return strcmp(pci, deny_pci) == 0;
      }

      static int (*real_open)(const char *, int, ...) = NULL;
      static int (*real_open64)(const char *, int, ...) = NULL;
      static int (*real_openat)(int, const char *, int, ...) = NULL;
      static int (*real_openat64)(int, const char *, int, ...) = NULL;

      int open(const char *pathname, int flags, ...) {
        if (!real_open) real_open = dlsym(RTLD_NEXT, "open");
        if (is_hidden_dri(AT_FDCWD, pathname)) { errno = ENOENT; return -1; }
        if (flags & (O_CREAT | O_TMPFILE)) {
          va_list ap;
          va_start(ap, flags);
          mode_t mode = (mode_t)va_arg(ap, int);
          va_end(ap);
          return real_open(pathname, flags, mode);
        }
        return real_open(pathname, flags);
      }

      int open64(const char *pathname, int flags, ...) {
        if (!real_open64) real_open64 = dlsym(RTLD_NEXT, "open64");
        if (is_hidden_dri(AT_FDCWD, pathname)) { errno = ENOENT; return -1; }
        if (flags & (O_CREAT | O_TMPFILE)) {
          va_list ap;
          va_start(ap, flags);
          mode_t mode = (mode_t)va_arg(ap, int);
          va_end(ap);
          return real_open64(pathname, flags, mode);
        }
        return real_open64(pathname, flags);
      }

      int openat(int dirfd, const char *pathname, int flags, ...) {
        if (!real_openat) real_openat = dlsym(RTLD_NEXT, "openat");
        if (is_hidden_dri(dirfd, pathname)) { errno = ENOENT; return -1; }
        if (flags & (O_CREAT | O_TMPFILE)) {
          va_list ap;
          va_start(ap, flags);
          mode_t mode = (mode_t)va_arg(ap, int);
          va_end(ap);
          return real_openat(dirfd, pathname, flags, mode);
        }
        return real_openat(dirfd, pathname, flags);
      }

      int openat64(int dirfd, const char *pathname, int flags, ...) {
        if (!real_openat64) real_openat64 = dlsym(RTLD_NEXT, "openat64");
        if (is_hidden_dri(dirfd, pathname)) { errno = ENOENT; return -1; }
        if (flags & (O_CREAT | O_TMPFILE)) {
          va_list ap;
          va_start(ap, flags);
          mode_t mode = (mode_t)va_arg(ap, int);
          va_end(ap);
          return real_openat64(dirfd, pathname, flags, mode);
        }
        return real_openat64(dirfd, pathname, flags);
      }
    '';
    buildPhase = ''
      $CC -shared -fPIC -O2 -Wall -Wextra -Werror "$src" -ldl -o libqs-vk-igpu.so
    '';
    installPhase = ''
      mkdir -p $out/lib
      cp libqs-vk-igpu.so $out/lib/
    '';
  };
  chromiumWrapped = pkgs.symlinkJoin {
    name = "chromium-igpu";
    paths = [ pkgs.chromium ];
    postBuild = ''
      if [ -L $out/bin ]; then
        rm $out/bin
        mkdir -p $out/bin
        ln -s ${pkgs.chromium}/bin/* $out/bin/
      fi
      rm -f $out/bin/chromium
      cat > $out/bin/chromium <<'EOF'
      #!${pkgs.bash}/bin/bash
      extra=()
      if [ -e /dev/dri/by-path/pci-0000:07:00.0-render ]; then
        node="$(${pkgs.coreutils}/bin/readlink -f /dev/dri/by-path/pci-0000:07:00.0-render)"
        has_override=0
        for arg in "$@"; do
          case "$arg" in
            --render-node-override=*) has_override=1 ;;
          esac
        done
        if [ "$has_override" -eq 0 ] && [ -e "$node" ]; then
          extra+=(--render-node-override="$node")
        fi
      fi
      exec ${pkgs.chromium}/bin/chromium "''${extra[@]}" "$@"
      EOF
      chmod +x $out/bin/chromium
    '';
  };
  qs-launch = pkgs.writeShellScriptBin "qs-launch" ''
    export MALLOC_CONF='narenas:2,background_thread:true,dirty_decay_ms:250,muzzy_decay_ms:250'
    export QSG_RHI_BACKEND=vulkan
    export VK_LOADER_DRIVERS_SELECT="radeon_icd.x86_64.json"
    export QS_VK_DENY_PCI="0000:03:00.0"
    export LD_PRELOAD="${qs-vk-igpu}/lib/libqs-vk-igpu.so''${LD_PRELOAD:+:$LD_PRELOAD}"
    export QML_IMPORT_PATH="/home/kaushik/.config/quickshell:/run/current-system/sw/lib/qt-6/qml"
    exec quickshell -n -d "$@"
  '';
in

{
  programs.git.enable = true;
  programs.localsend.enable = true;
  environment.pathsToLink = [
    "/lib/qt-6/qml"
    "/share/zsh-autosuggestions"
    "/share/zsh-powerlevel10k"
  ];

  environment.systemPackages = with pkgs; [

    (python3.withPackages (ps: with ps; [pip]))
    _7zip-zstd-rar
    btop
    eza
    chromiumWrapped
    fastfetch
    fd
    fzf
    gdu
    imagemagick_light
    jq
    less
    openssh
    poppler
    ripgrep
    which
    (yazi.override { _7zz = _7zip-zstd-rar; })
    zsh-autosuggestions
    zsh-patina
    zsh-powerlevel10k

    bluez
    bluez-tools
    brightnessctl
    impala
    jamesdsp
    lm_sensors
    pciutils
    playerctl
    usbutils
    wiremix
    wireless-regdb

    awww
    cliphist
    hyprlock
    kitty
    matugen
    quickshell
    qs-launch
    m3shapes.packages.${pkgs.stdenv.hostPlatform.system}.default
    servicecore
    niri-display-tweaks
    xwayland-satellite

    wl-clipboard
    xdg-utils
    qt6.qtwayland
    mpv-unwrapped
    obsidian
    antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-cli

    intellij-idea
    jdk
    rustc
    cargo
    rustfmt
    clippy
    rust-analyzer
    pkg-config
    clang
  ];

  environment.variables = {
    RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
  };
}
