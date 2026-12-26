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
  qs-launch = pkgs.writeShellScriptBin "qs-launch" ''
    export MALLOC_CONF='narenas:2,background_thread:true,dirty_decay_ms:250,muzzy_decay_ms:250'
    export QSG_RHI_BACKEND=vulkan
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
    chromium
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
