{ stdenv, pkg-config, pipewire }:

stdenv.mkDerivation {
  pname = "msi-mute-leds";
  version = "1.0";
  dontUnpack = true;
  src = ./msi-mute-leds.c;

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ pipewire ];

  buildPhase = ''
    runHook preBuild
    $CC -O2 -std=c11 -Wall -Wextra -Werror -s "$src" \
      $(pkg-config --cflags --libs libpipewire-0.3) \
      -o msi-mute-leds
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 msi-mute-leds "$out/bin/msi-mute-leds"
    runHook postInstall
  '';
}
