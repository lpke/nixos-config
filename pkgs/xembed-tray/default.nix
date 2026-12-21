{ stdenv, cmake, pkg-config, kdePackages, libxcb, libxcb-image, libxcb-util, libxtst }:

# Build only Plasma's XEmbed bridge from the same release as the desktop.
stdenv.mkDerivation {
  pname = "xembed-tray";
  inherit (kdePackages.plasma-workspace) version src;
  patches = [ ./battlenet.patch ];
  postPatch = ''
    cp ${./CMakeLists.txt} CMakeLists.txt
    echo "#define WORKSPACE_VERSION_STRING \"$version\"" > xembed-sni-proxy/config-workspace.h
  '';
  nativeBuildInputs = [
    cmake pkg-config kdePackages.extra-cmake-modules kdePackages.wrapQtAppsHook
  ];
  buildInputs = [
    kdePackages.qtbase kdePackages.kdbusaddons kdePackages.kwindowsystem
    kdePackages.kcoreaddons kdePackages.kcrash
    libxcb libxcb-image libxcb-util libxtst
  ];
}
