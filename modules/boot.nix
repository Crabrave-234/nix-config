{ lib, config, pkgs, ... }:

{
  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 5;
    consoleMode = "max";
  };

  boot.loader.timeout = 0;
  boot.tmp.cleanOnBoot = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelPackages = pkgs.linuxPackages_latest;
  hardware.cpu.amd.updateMicrocode = true;
 
  boot.initrd = {
    includeDefaultModules = false;
    compressor = "zstd";
    compressorArgs = ["-3" "-T0" ];
    kernelModules = [ "amdgpu" ];
  };

  boot.extraModprobeConfig = ''
    options btusb enable_autosuspend=0
    options mt7921e disable_aspm=1
  '';

  boot.kernel.sysctl = {
    "net.ipv4.fib_multipath_hash_policy" = 1;
    "vm.swappiness" = 150;
    "vm.watermark_boost_factor" = 0;
    "vm.watermark_scale_factor" = 125;
    "vm.page-cluster" = 0;
  };

  hardware.enableRedistributableFirmware = false;
  hardware.firmware = [
    (pkgs.runCommand "linux-firmware-minimal" { } ''
      mkdir -p $out/lib/firmware
      for dir in amd amdgpu amd-ucode mediatek; do
        cp -r ${pkgs.linux-firmware}/lib/firmware/$dir $out/lib/firmware/$dir
      done
    '')
  ];

 hardware.graphics = {
    enable = true;
  };

  systemd.network.wait-online.enable = false;
  systemd.services.tlp.before = lib.mkForce [ ];
  systemd.coredump.enable = false;
  programs.localsend.enable = true;
  services.speechd.enable = lib.mkForce false;
  services.lvm.enable = false;
  services.logrotate.enable = false;
  services.fstrim.enable = true;
}
