{ lib, ... }:

{
  imports = [
    ./theme.nix
    ./nvim.nix
    ./yt-dlp.nix
  ];

  modules.yt-dlp.enable = true;

  home.username = "kaushik";
  home.homeDirectory = "/home/kaushik";
  home.stateVersion = "26.11";

  programs.home-manager.enable = true;

  home.file = {
    ".zshrc".source = ./dotfiles/.zshrc;
    ".p10k.zsh".source = ./dotfiles/.p10k.zsh;
    ".gitconfig".source = ./dotfiles/.gitconfig;
  };

  xdg.configFile = {
    "autostart/gnome-keyring-pkcs11.desktop".text = ''
      [Desktop Entry]
      Hidden=true
    '';
    "autostart/gnome-keyring-secrets.desktop".text = ''
      [Desktop Entry]
      Hidden=true
    '';
    "btop".source = ./dotfiles/btop;
    "chromium-flags.conf".source = ./dotfiles/chromium-flags.conf;
    "cmus/rc".source = ./dotfiles/cmus/rc;
    "cmus/yazi.theme".source = ./dotfiles/cmus/yazi.theme;
    "fastfetch".source = ./dotfiles/fastfetch;
    "hypr".source = ./dotfiles/hypr;
    "kitty".source = ./dotfiles/kitty;
    "matugen".source = ./dotfiles/matugen;
    "mimeapps.list".source = ./dotfiles/mimeapps.list;
    "mpv".source = ./dotfiles/mpv;
    "niri".source = ./dotfiles/niri;
    "quickshell".source = lib.cleanSourceWith {
      src = ./dotfiles/quickshell;
      filter = path: _type:
        let
          rel = lib.removePrefix (toString ./dotfiles/quickshell + "/") (toString path);
        in
        rel != "servicecore" && !(lib.hasPrefix "servicecore/" rel);
    };
    "user-dirs.conf".source = ./dotfiles/user-dirs.conf;
    "user-dirs.dirs".source = ./dotfiles/user-dirs.dirs;
    "user-dirs.locale".source = ./dotfiles/user-dirs.locale;
    "yazi".source = ./dotfiles/yazi;
  };
}
