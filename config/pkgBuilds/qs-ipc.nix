{ stdenv }:

stdenv.mkDerivation {
  pname = "qs-ipc";
  version = "1.0";
  dontUnpack = true;
  src = ./qs-ipc.c;

  buildPhase = ''
    $CC -O2 -std=c11 -Wall -Wextra -Werror -s "$src" -o qs-ipc
  '';

  installPhase = ''
    mkdir -p $out/bin
    cp qs-ipc $out/bin/
  '';
}
