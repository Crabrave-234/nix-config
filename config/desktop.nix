{ config, lib, pkgs, ... }:

let
  westonIni = (pkgs.formats.ini { }).generate "weston.ini" {
    libinput = {
      enable-tap = config.services.libinput.mouse.tapping;
      left-handed = config.services.libinput.mouse.leftHanded;
    };
    keyboard = {
      keymap_model = config.services.xserver.xkb.model;
      keymap_layout = config.services.xserver.xkb.layout;
      keymap_variant = config.services.xserver.xkb.variant;
      keymap_options = config.services.xserver.xkb.options;
    };
  };

  sddmWeston = pkgs.writeShellScript "sddm-weston-igpu" ''
    args=()
    if [ -e /dev/dri/by-path/pci-0000:07:00.0-card ]; then
      card="$(${pkgs.coreutils}/bin/basename "$(${pkgs.coreutils}/bin/readlink -f /dev/dri/by-path/pci-0000:07:00.0-card)")"
      args+=(--drm-device="$card")
    fi
    exec ${lib.getExe pkgs.weston} "''${args[@]}" --shell=kiosk -c ${westonIni}
  '';
  sddmTheme = pkgs.runCommand "sddm-hyprlock-match" { } ''
    mkdir -p $out/share/sddm/themes/hyprlock-match
    cp -r ${./system/sddm-theme}/* $out/share/sddm/themes/hyprlock-match/
  '';
in
{
  environment.systemPackages = [ sddmTheme ];

  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
    theme = "hyprlock-match";
    settings.Wayland.CompositorCommand = toString sddmWeston;
  };

  programs.dconf.enable = true;
  xdg.sounds.enable = false;

  programs.niri = {
    enable = true;
    useNautilus = false;
  };

  security.pam.services.hyprlock = { };

  xdg.portal = {
    enable = true;
    extraPortals = [pkgs.xdg-desktop-portal-gtk];
  };

  fonts = {
    enableDefaultPackages = false;

    packages = with pkgs; [
      noto-fonts
      noto-fonts-color-emoji
      liberation_ttf
      nerd-fonts.caskaydia-cove
      material-symbols
      poppins
      inter
      rubik
    ];

    fontconfig = {
      enable = true;
      antialias = true;

      hinting = {
        enable = true;
        style = "slight";
        autohint = false;
      };
      
      subpixel = {
        rgba = "rgb";
        lcdfilter = "default";
      };

      localConf = ''
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
        <fontconfig>
          <match target="font">
            <edit name="dpi" mode="assign">
              <double>102</double>
            </edit>
          </match>
        </fontconfig>
      '';
    };
  };
}
