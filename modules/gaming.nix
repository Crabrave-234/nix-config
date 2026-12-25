{ pkgs, ... }:

let
  phonepadPython = pkgs.python3.withPackages (ps: [
    ps.evdev
    ps.aiohttp
  ]);
  phonepad = pkgs.writeShellScriptBin "phonepad" ''
    exec ${phonepadPython}/bin/python3 ${./phonepad}/phonepad.py "$@"
  '';
in
{
  hardware.graphics.enable32Bit = true;
  services.pipewire.alsa.support32Bit = true;
  programs.gamemode.enable = true;

  networking.firewall.allowedTCPPorts = [ 8765 ];
  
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
    phonepad
  ];
}
