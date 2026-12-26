{ config, pkgs, m3shapes, antigravity-nix, ... }:

let
  servicecore = pkgs.stdenv.mkDerivation {
    pname = "servicecore";
    version = "1.0";
    src = ../dotfiles/quickshell/servicecore;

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

    # CMakeLists.txt installs to "servicecore/" relative to CMAKE_INSTALL_PREFIX
    postInstall = ''
      mkdir -p $out/lib/qt-6/qml
      mv $out/servicecore $out/lib/qt-6/qml/servicecore
    '';
  };
in
{
  programs.nix-ld.enable = true;
  programs.git.enable = true;
  programs.neovim = {
    enable = true;
    defaultEditor = true;
  };
  programs.chromium.enable = true;

  environment.pathsToLink = [
    "/lib/qt-6/qml"
    "/share/zsh-autosuggestions"
    "/share/zsh-powerlevel10k"
  ];

  environment.systemPackages = with pkgs; [
    # CLI & Utilities
    p7zip
    chromium
    btop
    eza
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
    yazi
    zsh-autosuggestions
    zsh-patina
    zsh-powerlevel10k
    # Hardware, Networking & Audio
    amdgpu_top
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
    # Wayland, Hyprland & Desktop
    awww
    bibata-cursors
    catppuccin-gtk
    cliphist
    grim
    hypridle
    hyprshot
    kitty
    matugen
    quickshell
    m3shapes.packages.${pkgs.stdenv.hostPlatform.system}.default
    servicecore
    slurp
    wl-clipboard
    xdg-user-dirs
    xdg-utils
    qt6.qtwayland
    mpv
    obsidian
    # Development
    intellij-idea
    maven
    # Rust toolchain
    rustc
    cargo
    rustfmt
    clippy
    rust-analyzer
    pkg-config
    # AI Stuff
    llama-cpp-vulkan
    opencode
    antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-cli
  ];

  environment.variables = {
    RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
  };
}
