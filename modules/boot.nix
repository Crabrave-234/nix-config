{ config, pkgs, ... }:

{
  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 5;
    consoleMode = "max";
  };

  boot.loader.timeout = 0;

  boot.initrd = {
    includeDefaultModules = false;
    compressor = "zstd";
    compressorArgs = ["-3" "-T0" ];
    kernelModules = [ "amdgpu" ];
  };

  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelPackages = pkgs.linuxPackages_latest;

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

  boot.tmp.cleanOnBoot = true;

  hardware.enableRedistributableFirmware = false;
  hardware.firmware = [
    (pkgs.runCommand "linux-firmware-minimal" { } ''
      mkdir -p $out/lib/firmware
      for dir in amd amdgpu amd-ucode mediatek; do
        cp -r ${pkgs.linux-firmware}/lib/firmware/$dir $out/lib/firmware/$dir
      done
    '')
  ];
  hardware.cpu.amd.updateMicrocode = true;
  hardware.graphics = {
    enable = true;
    enable32Bit = false;
  };

  services.fstrim.enable = true;
}
