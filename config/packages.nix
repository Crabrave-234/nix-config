{ config, pkgs, m3shapes, ... }:

let
  servicecore = pkgs.callPackage ./pkgBuilds/servicecore.nix { };
  niri-display-tweaks = pkgs.callPackage ./pkgBuilds/niri-display-tweaks.nix { };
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
    less
    openssh
    which

    bluez
    bluez-tools
    brightnessctl
    impala
    jamesdsp
    lm_sensors
    pciutils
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
  ];
}
