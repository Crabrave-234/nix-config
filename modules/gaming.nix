{ pkgs, ... }:

{
  hardware.graphics.enable32Bit = true;
  services.pipewire.alsa.support32Bit = true;
  programs.gamemode.enable = true;

  environment.systemPackages = with pkgs; [
    lutris
    winetricks
    gamemode
    qbittorrent
    amdgpu_top
  ];
}
