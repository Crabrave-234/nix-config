{ config, pkgs, ... }:

{
  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 5;
    consoleMode = "max";
  };

  boot.loader.timeout = 0;

  boot.initrd = {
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

  hardware.enableRedistributableFirmware = true;
  hardware.cpu.amd.updateMicrocode = config.hardware.enableRedistributableFirmware;
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  services.fstrim.enable = true;
}
