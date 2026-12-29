{ stdenv, pkg-config, wayland, }:

stdenv.mkDerivation {
  pname = "niri-display-tweaks";
  version = "1.0";
  src = ../../userspace/dotfiles/niri/niri-display-tweaks;

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ wayland ];

  buildPhase = ''
    $CC -Os -std=c11 -Wall -Wextra -Werror \
      -flto -ffunction-sections -fdata-sections -fno-asynchronous-unwind-tables \
      corners.c \
      protocols/wlr-layer-shell-unstable-v1-protocol.c \
      protocols/xdg-shell-protocol.c \
      -Iprotocols \
      $(pkg-config --cflags --libs wayland-client) -lm \
      -Wl,--gc-sections -s \
      -o niri-display-tweaks
  '';

  installPhase = ''
    mkdir -p $out/bin
    cp niri-display-tweaks $out/bin/
  '';
}
