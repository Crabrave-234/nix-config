{ stdenv, cmake, ninja, pkg-config, qt6, udev, }:

stdenv.mkDerivation {
  pname = "servicecore";
  version = "1.0";
  src = ../../userspace/dotfiles/quickshell/servicecore;

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    udev
  ];

  dontWrapQtApps = true;

  postInstall = ''
    mkdir -p $out/lib/qt-6/qml
    mv $out/servicecore $out/lib/qt-6/qml/servicecore
  '';
}
