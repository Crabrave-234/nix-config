{ lib, nvf, ... }:

{
  imports = [
    ../hardware-configuration.nix
    ./system/boot.nix
    ./system/networking.nix
    ./system/hardware.nix
    ./users.nix
    ./workloads/gaming/gaming.nix
    ./workloads/llama.nix
    ./workloads/vfio.nix
    ./packages/packages.nix
    ./desktop.nix
  ];

  modules = {
    gaming.enable = true;
    llama.enable = true;
    vfio.enable = false;
  };

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
  };

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 7d";
  };

  nix.channel.enable = false;

  systemd.oomd = {
    enable = true;
    enableRootSlice = true;
    enableUserSlices = true;
  };

  services.journald.settings.Journal = {
    Audit = "keep";
    SystemMaxUse = "50M";
    RuntimeMaxUse = "20M";
  };

  environment.defaultPackages = lib.mkForce [ ];
  programs.nano.enable = false;
  programs.command-not-found.enable = false;
  
  programs.nh = {
    enable = true;
    flake = "/etc/nixos"; 
  };

  nixpkgs.config.allowUnfree = true;

  time.timeZone = "Asia/Kolkata";
  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = "us";

  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  documentation = {
    man.enable = false;
    doc.enable = false;
    info.enable = false;
    dev.enable = false;
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";
    sharedModules = [ nvf.homeModules.nvf ];
    users.kaushik = import ./userspace/home.nix;
  };

  system.stateVersion = "26.11";
}
