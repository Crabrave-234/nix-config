{ pkgs, ... }:

{
  hardware.graphics.enable32Bit = true;
  services.pipewire.alsa.support32Bit = true;
  programs.gamemode.enable = true;
  
  programs.appimage = {
    enable = true;
    binfmt = true;
    package = pkgs.appimage-run.override {
      extraPkgs = pkgs: [ pkgs.temurin-bin-8 ];
    };
  };

  environment.systemPackages = with pkgs; [
    lutris
    winetricks
    gamemode
    qbittorrent
    amdgpu_top
  ];
}
