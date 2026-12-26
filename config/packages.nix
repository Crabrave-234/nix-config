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
  vcgt-apply = pkgs.stdenv.mkDerivation {
    pname = "vcgt-apply";
    version = "1.0";
    src = ./userspace/dotfiles/niri/vcgt_apply.c;
    dontUnpack = true;
    buildPhase = ''
      $CC -O2 -Wall -Wextra -Werror -o vcgt-apply $src -lm
    '';
    installPhase = ''
      mkdir -p $out/bin
      cp vcgt-apply $out/bin/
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
    hyprshot
    kitty
    matugen
    quickshell
    m3shapes.packages.${pkgs.stdenv.hostPlatform.system}.default
    servicecore
    vcgt-apply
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
