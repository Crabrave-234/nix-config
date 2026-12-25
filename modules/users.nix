{ pkgs, ... }:

{
  programs.zsh = {
    enable = true;
    enableGlobalCompInit = false;
    promptInit = "";
  };

  users.users."kaushik" = {
    isNormalUser = true;
    description = "kaushik";
    shell = pkgs.zsh;
    extraGroups = [ "wheel" "video" "audio" "uinput" ];
  };
}
