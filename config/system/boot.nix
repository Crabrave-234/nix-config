{ lib, config, pkgs, ... }:

let
  bootAnimationPlymouth = pkgs.runCommand "boot-animation-plymouth" {
    nativeBuildInputs = [ pkgs.librsvg ];
  } ''
    themeDir="$out/share/plymouth/themes/boot-animation"
    mkdir -p "$themeDir"
    cp ${./plymouth-theme}/* "$themeDir/"
    rsvg-convert -w 150 -h 150 \
      ${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake-white.svg \
      -o "$themeDir/logo.png"
    substituteInPlace "$themeDir/boot-animation.plymouth" \
      --replace-fail "@THEME_DIR@" "$themeDir"
  '';
in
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
 
  boot.consoleLogLevel = 3;
  boot.kernelParams = [
    "quiet"
    "udev.log_level=3"
    "rd.udev.log_level=3"
    "systemd.show_status=auto"
    "rd.systemd.show_status=auto"
    "vt.global_cursor_default=0"
  ];

  boot.plymouth = {
    enable = true;
    theme = "boot-animation";
    themePackages = [ bootAnimationPlymouth ];
  };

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

  systemd.services.plymouth-quit.serviceConfig.ExecStart = [
    ""
    "-${config.boot.plymouth.package}/bin/plymouth quit --retain-splash"
  ];

  systemd.services.systemd-boot-random-seed.enable = false;
  systemd.services.boot-random-seed-late = {
    description = "Update Boot Loader Random Seed (Deferred)";
    wantedBy = [ "multi-user.target" ];
    after = [ "local-fs.target" "systemd-random-seed.service" ];
    unitConfig = {
      ConditionVirtualization = "!container";
      ConditionPathExists = [
        "|/sys/firmware/efi/efivars/LoaderFeatures-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f"
        "|/sys/firmware/efi/efivars/StubFeatures-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f"
      ];
    };
    environment.SYSTEMD_ESP_PATH = "/boot";
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${config.systemd.package}/bin/bootctl --graceful random-seed";
    };
  };

  systemd.network.wait-online.enable = false;
  systemd.services.tlp.before = lib.mkForce [ ];
  systemd.coredump.enable = false;
  services.speechd.enable = lib.mkForce false;
  services.lvm.enable = false;
  services.logrotate.enable = false;
  services.fstrim.enable = true;
}
