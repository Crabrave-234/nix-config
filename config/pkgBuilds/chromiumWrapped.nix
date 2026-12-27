{ symlinkJoin, chromium, bash, coreutils, }:

symlinkJoin {
  name = "chromium-igpu";
  paths = [ chromium ];
  postBuild = ''
    if [ -L $out/bin ]; then
      rm $out/bin
      mkdir -p $out/bin
      ln -s ${chromium}/bin/* $out/bin/
    fi
    rm -f $out/bin/chromium
    cat > $out/bin/chromium <<'EOF'
    #!${bash}/bin/bash
    extra=()
    if [ -e /dev/dri/by-path/pci-0000:07:00.0-render ]; then
      node="$(${coreutils}/bin/readlink -f /dev/dri/by-path/pci-0000:07:00.0-render)"
      has_override=0
      for arg in "$@"; do
        case "$arg" in
          --render-node-override=*) has_override=1 ;;
        esac
      done
      if [ "$has_override" -eq 0 ] && [ -e "$node" ]; then
        extra+=(--render-node-override="$node")
      fi
    fi
    exec ${chromium}/bin/chromium "''${extra[@]}" "$@"
    EOF
    chmod +x $out/bin/chromium
  '';
}
