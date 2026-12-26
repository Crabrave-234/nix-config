{ ... }:

{
  imports = [
    ./theme.nix
  ];

  home.username = "kaushik";
  home.homeDirectory = "/home/kaushik";
  home.stateVersion = "27.05";

  programs.home-manager.enable = true;

  home.file = {
    ".zshrc".source = ./dotfiles/.zshrc;
    ".p10k.zsh".source = ./dotfiles/.p10k.zsh;
    ".gitconfig".source = ./dotfiles/.gitconfig;
  };

  xdg.configFile = {
    "btop".source = ./dotfiles/btop;
    "chromium-flags.conf".source = ./dotfiles/chromium-flags.conf;
    "fastfetch".source = ./dotfiles/fastfetch;
    "hypr".source = ./dotfiles/hypr;
    "kitty".source = ./dotfiles/kitty;
    "matugen".source = ./dotfiles/matugen;
    "mimeapps.list".source = ./dotfiles/mimeapps.list;
    "mpv".source = ./dotfiles/mpv;
    "nvim".source = ./dotfiles/nvim;
    "quickshell".source = ./dotfiles/quickshell;
    "user-dirs.conf".source = ./dotfiles/user-dirs.conf;
    "user-dirs.dirs".source = ./dotfiles/user-dirs.dirs;
    "user-dirs.locale".source = ./dotfiles/user-dirs.locale;
    "xsettingsd".source = ./dotfiles/xsettingsd;
    "yazi".source = ./dotfiles/yazi;
  };
}
