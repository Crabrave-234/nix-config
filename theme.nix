{ config, pkgs, ... }:

let
  themeName = "adw-gtk3-dark";
  fontName = "Inter Display";
  fontSize = 11;
  iconName = "Papirus-Dark";
  cursorName = "Bibata-Modern-Classic";
  cursorSize = 24;

  gtkSettingsIni = pkgs.writeText "gtk-settings.ini" ''
    [Settings]
    gtk-application-prefer-dark-theme=1
    gtk-cursor-theme-name=${cursorName}
    gtk-cursor-theme-size=${toString cursorSize}
    gtk-font-name=${fontName} ${toString fontSize}
    gtk-icon-theme-name=${iconName}
    gtk-theme-name=${themeName}
  '';

  # Import the mutable matugen-generated file directly so the gtk-* directories
  # can remain pure read-only Nix store symlinks.
  gtkCss = pkgs.writeText "gtk.css" ''
    @import url("file://${config.xdg.cacheHome}/gtk-colors.css");
  '';

  gtkDir = name: pkgs.linkFarm name [
    { name = "settings.ini"; path = gtkSettingsIni; }
    { name = "gtk.css"; path = gtkCss; }
  ];

  qtctConf = name: pkgs.writeText "${name}.conf" ''
    [Appearance]
    color_scheme_path=${config.xdg.cacheHome}/qtct-colors.conf
    custom_palette=true
    icon_theme=${iconName}
    standard_dialogs=gtk3
    style=Fusion

    [Fonts]
    fixed="CaskaydiaCove Nerd Font,${toString fontSize},-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    general="${fontName},${toString fontSize},-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
  '';

  qtctDir = name: pkgs.linkFarm name [
    { name = "${name}.conf"; path = qtctConf name; }
  ];
in
{
  home.packages = with pkgs; [
    adw-gtk3
    papirus-icon-theme
  ];

  # Sets QT_QPA_PLATFORMTHEME and installs qt5ct/qt6ct without writing inside
  # ~/.config/qt5ct or ~/.config/qt6ct.
  qt = {
    enable = true;
    platformTheme.name = "qtct";
    style.name = "fusion";
  };

  # Symlink the entire directories instead of individual files inside them.
  # (Requires disabling `gtk.enable` and `home.pointerCursor.gtk.enable` so
  # Home Manager doesn't write child files into gtk-3.0/ or gtk-4.0/.)
  xdg.configFile = {
    "gtk-3.0".source = gtkDir "gtk-3.0";
    "gtk-4.0".source = gtkDir "gtk-4.0";
    "qt5ct".source = qtctDir "qt5ct";
    "qt6ct".source = qtctDir "qt6ct";
  };

  home.pointerCursor = {
    enable = true;
    gtk.enable = false;
    x11.enable = true;
    name = cursorName;
    size = cursorSize;
    package = pkgs.runCommand "bibata-modern-classic" { } ''
      mkdir -p $out/share/icons
      cp -r ${pkgs.bibata-cursors}/share/icons/${cursorName} $out/share/icons/
    '';
  };

  # Keeps libadwaita, portals, and GNOME/GTK4 apps in sync
  dconf.settings."org/gnome/desktop/interface" = {
    color-scheme = "prefer-dark";
    gtk-theme = themeName;
    icon-theme = iconName;
    cursor-theme = cursorName;
    cursor-size = cursorSize;
    font-name = "${fontName} ${toString fontSize}";
  };
}
