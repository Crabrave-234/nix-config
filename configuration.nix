{ lib, nixvim, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./modules/boot.nix
    ./modules/networking.nix
    ./modules/power.nix
    ./modules/hardware.nix
    ./modules/desktop.nix
    ./modules/services.nix
    ./modules/users.nix
    ./modules/packages.nix
    #./modules/gaming.nix
  ];

  nix.settings = {
    auto-optimise-store = true;
    experimental-features = [ "nix-command" "flakes" ];
    extra-substituters = [ "https://hyprland.cachix.org" ];
    extra-trusted-public-keys = [ "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc=" ];
    substituters = lib.mkForce [ "https://nixos-cache-proxy.cofob.dev" ];
  };

  nix.channel.enable = false;
  nix.registry = lib.mkForce { };

  services.journald.settings.Journal = {
    Audit = "keep";
    SystemMaxUse = "50M";
    RuntimeMaxUse = "20M";
  };

  nix.gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 7d";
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
    users.kaushik = import ./home.nix;
  };

  system.stateVersion = "27.05";
}
