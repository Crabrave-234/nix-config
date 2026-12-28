{ pkgs, antigravity-nix, ... }:

let
  chromiumWrapped = pkgs.callPackage ../pkgBuilds/chromiumWrapped.nix { };
in
{
  home.packages = with pkgs; [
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
    poppler
    ripgrep
    (yazi.override { _7zz = _7zip-zstd-rar; })
    zsh-autosuggestions
    zsh-patina
    zsh-powerlevel10k

    playerctl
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

  home.sessionVariables = {
    RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
  };
}
