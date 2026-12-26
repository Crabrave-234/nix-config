{ lib, ... }:

{
  systemd.network.wait-online.enable = false;
  systemd.services.tlp.before = lib.mkForce [ ];
  systemd.coredump.enable = false;
  programs.localsend.enable = true;
  services.speechd.enable = lib.mkForce false;
  services.lvm.enable = false;
  services.logrotate.enable = false;
}
