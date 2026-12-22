{ ... }:

{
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
  '';
}
