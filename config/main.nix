{ lib, nixvim, ... }:

{
  imports = [
    ../hardware-configuration.nix
    ./system/boot.nix
    ./system/networking.nix
    ./system/hardware.nix
    ./userspace/users.nix
    ./gaming/gaming.nix
    ./packages.nix
    ./desktop.nix
  ];

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
    substituters = lib.mkForce [
      "https://nixos-cache-proxy.cofob.dev"
      "https://cache.nixos.org"
    ];
  };

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 7d";
  };

  nix.channel.enable = false;
  nix.registry = lib.mkForce { };

  services.journald.settings.Journal = {
    Audit = "keep";
    SystemMaxUse = "50M";
    RuntimeMaxUse = "20M";
  };

  environment.defaultPackages = lib.mkForce [ ];
  programs.nano.enable = false;
  programs.command-not-found.enable = false;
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
    sharedModules = [ nixvim.homeModules.nixvim ];
    users.kaushik = import ./userspace/home.nix;
  };

  system.stateVersion = "26.11";
}
