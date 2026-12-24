{ pkgs, ... }:

{
  services.displayManager.ly.enable = true;
  programs.dconf.enable = true;

  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
  };

  xdg.sounds.enable = false;

  xdg.portal = {
    enable = true;

    extraPortals = [
      pkgs.xdg-desktop-portal-gtk
    ];

    config.hyprland.default = [ "hyprland" "gtk" ];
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
