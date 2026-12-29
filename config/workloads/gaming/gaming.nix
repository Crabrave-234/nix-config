{ config, lib, pkgs, ... }:

let
  phonepadPython = pkgs.python3.withPackages (ps: [
    ps.evdev
    ps.aiohttp
  ]);
  phonepad = pkgs.writeShellScriptBin "phonepad" ''
    exec ${phonepadPython}/bin/python3 ${./.}/phonepad.py "$@"
  '';
  lutrisWrapped = pkgs.symlinkJoin {
    name = "lutris-clean-env";
    paths = [ pkgs.lutris ];
    postBuild = ''
      if [ -L $out/bin ]; then
        rm $out/bin
        mkdir -p $out/bin
        ln -s ${pkgs.lutris}/bin/* $out/bin/
      fi
      rm -f $out/bin/lutris
      cat > $out/bin/lutris <<'EOF'
      #!${pkgs.bash}/bin/bash
      for var in QT_QPA_PLATFORMTHEME QT_STYLE_OVERRIDE VK_DRIVER_FILES QSG_RHI_BACKEND MALLOC_CONF QML_IMPORT_PATH; do
        orig_var="QS_ORIG_$var"
        if [ "''${!orig_var+x}" = "x" ]; then
          export "$var=''${!orig_var}"
        elif [ "$var" = "VK_DRIVER_FILES" ] || [ "$var" = "QSG_RHI_BACKEND" ] || [ "$var" = "MALLOC_CONF" ] || [ "$var" = "QML_IMPORT_PATH" ]; then
          unset "$var"
        fi
        unset "$orig_var"
      done
      unset QS_ICON_THEME
      exec ${pkgs.lutris}/bin/lutris "$@"
      EOF
      chmod +x $out/bin/lutris
      if [ -d ${pkgs.lutris}/share/applications ]; then
        rm -rf $out/share/applications
        mkdir -p $out/share/applications
        for f in ${pkgs.lutris}/share/applications/*; do
          if [ -f "$f" ]; then
            sed "s|${pkgs.lutris}/bin/lutris|$out/bin/lutris|g" "$f" > "$out/share/applications/$(basename "$f")"
          fi
        done
      fi
    '';
  };
in
{
  options.modules.gaming.enable = lib.mkEnableOption "gaming tools and 32-bit graphics/audio support";

  config = lib.mkIf config.modules.gaming.enable {
    hardware.graphics.enable32Bit = true;
    services.pipewire.alsa.support32Bit = true;
    programs.gamemode.enable = true;

    networking.firewall.allowedTCPPorts = [ 8765 ];

    programs.appimage = {
      enable = true;
      binfmt = true;
      package = pkgs.appimage-run.override {
        extraPkgs = pkgs: [ pkgs.temurin-bin-8 ];
      };
    };

    environment.systemPackages = with pkgs; [
      lutrisWrapped
      winetricks
      gamemode
      qbittorrent
      amdgpu_top
      phonepad
    ];
  };
}
