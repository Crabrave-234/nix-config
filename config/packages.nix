{ config, pkgs, m3shapes, antigravity-nix, ... }:

let
  servicecore = pkgs.callPackage ./pkgBuilds/servicecore.nix { };
  niri-display-tweaks = pkgs.callPackage ./pkgBuilds/niri-display-tweaks.nix { };
  chromiumWrapped = pkgs.callPackage ./pkgBuilds/chromiumWrapped.nix { };
  qs-launch = pkgs.callPackage ./pkgBuilds/qs-launch.nix { };
  qs-ipc = pkgs.callPackage ./pkgBuilds/qs-ipc.nix { };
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
    (python3.withPackages (ps: with ps; [ pip ]))
    p7zip
    unrar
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
    qs-ipc
    m3shapes.packages.${pkgs.stdenv.hostPlatform.system}.default
    servicecore
    niri-display-tweaks
    xwayland-satellite

    wl-clipboard
    xdg-utils
    qt6.qtwayland
    mpv-unwrapped
    cmus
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
