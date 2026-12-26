{ lib, ... }:

{
  systemd.network.wait-online.enable = false;
  systemd.services.tlp.before = lib.mkForce [ ];
  programs.localsend.enable = true;
  services.speechd.enable = lib.mkForce false;
}
