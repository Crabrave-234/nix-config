{ pkgs, ... }:

let
  msi-mute-leds = pkgs.callPackage ../packages/pkgBuilds/msi-mute-leds.nix { };
in
{
  hardware.uinput.enable = true;

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        Experimental = true;
        FastConnectable = true;
      };
      Policy = {
        AutoEnable = true;
      };
    };
  };

  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
    wireplumber = {
      enable = true;
      extraConfig."51-bluez-aac" = {
        "monitor.bluez.rules" = [
          {
            matches = [
              { "device.name" = "~bluez_card.*"; }
            ];
            actions = {
              update-props = {
                "bluez5.a2dp.aac.bitratemode" = 0;
              };
            };
          }
        ];
      };
    };
  };

  services.upower.enable = true;
  services.tlp = {
    enable = true;
    settings = {
      CPU_ENERGY_PERF_POLICY_ON_AC = "balance_power";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power";
      CPU_ENERGY_PERF_POLICY_ON_SAV = "power";
      CPU_BOOST_ON_AC = 0;
      CPU_BOOST_ON_BAT = 0;
      CPU_BOOST_ON_SAV = 0;
      RUNTIME_PM_ON_AC = "auto";
      RUNTIME_PM_ON_BAT = "auto";
      RUNTIME_PM_ON_SAV = "auto";
      RUNTIME_PM_DRIVER_DENYLIST = "xhci_hcd";
      USB_DENYLIST = "0e8d:0608";
      USB_EXCLUDE_BTUSB = 1;
      CPU_SCALING_MIN_FREQ_ON_AC = 413000;
      CPU_SCALING_MAX_FREQ_ON_AC = 2600000;
      CPU_SCALING_MIN_FREQ_ON_BAT = 413000;
      CPU_SCALING_MAX_FREQ_ON_BAT = 2600000;
      CPU_SCALING_MIN_FREQ_ON_SAV = 413000;
      CPU_SCALING_MAX_FREQ_ON_SAV = 2600000;
      STOP_CHARGE_THRESH_BAT1 = 80;
      START_CHARGE_THRESH_BAT1 = 70;
    };
  };

  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 100;
    priority = 100;
  };

  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", ATTR{idProduct}=="0608", TEST=="power/control", ATTR{power/control}="on"
    ACTION=="add|change", ENV{DEVTYPE}=="disk", KERNEL=="nvme[0-9]*n[0-9]*", ATTR{queue/scheduler}="none"
    SUBSYSTEM=="powercap", KERNEL=="intel-rapl:*", RUN+="${pkgs.coreutils}/bin/chmod 0444 /sys/class/powercap/%k/energy_uj"
    ACTION=="add", SUBSYSTEM=="leds", KERNEL=="platform::mute", ATTR{trigger}="none", RUN+="${pkgs.coreutils}/bin/chgrp audio %S%p/brightness", RUN+="${pkgs.coreutils}/bin/chmod 0664 %S%p/brightness"
    ACTION=="add", SUBSYSTEM=="leds", KERNEL=="platform::micmute", ATTR{trigger}="none", RUN+="${pkgs.coreutils}/bin/chgrp audio %S%p/brightness", RUN+="${pkgs.coreutils}/bin/chmod 0664 %S%p/brightness"
  '';

  systemd.user.services.msi-mute-leds = {
    description = "Sync PipeWire mute state to MSI EC LEDs";
    after = [ "pipewire.service" "wireplumber.service" ];
    partOf = [ "pipewire.service" ];
    wantedBy = [ "default.target" ];
    serviceConfig = {
      ExecStart = "${msi-mute-leds}/bin/msi-mute-leds";
      Restart = "always";
      RestartSec = 2;
    };
  };

}
