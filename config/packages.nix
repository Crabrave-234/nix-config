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
  hypr-corners = pkgs.stdenv.mkDerivation {
    pname = "hypr-corners";
    version = "1.0";
    src = ./userspace/dotfiles/niri/hypr-corners;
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
        -o hypr-corners
    '';
    installPhase = ''
      mkdir -p $out/bin
      cp hypr-corners $out/bin/
    '';
  };
in

{
  programs.git.enable = true;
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
    hyprshot
    kitty
    matugen
    quickshell
    m3shapes.packages.${pkgs.stdenv.hostPlatform.system}.default
    servicecore
    hypr-corners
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
