{ lib, buildNpmPackage, fetchFromCodeberg, kdePackages, zip }:

# Krohnkite 0.9.9.2, held back from nixpkgs' 0.9.11.0.
#
# 0.9.11.0 ignores the floating rules and layout choices in
# user/plasma/apps/krohnkite.nix, and none of the patches below apply to it.
# Port the settings and the patches together, then return to
# kdePackages.krohnkite.
buildNpmPackage (finalAttrs: {
  pname = "krohnkite";
  version = "0.9.9.2";

  src = fetchFromCodeberg {
    owner = "anametologin";
    repo = "Krohnkite";
    rev = finalAttrs.version;
    hash = "sha256-gulKg23BeWL270B2omRYJIuAHIsKu1cBVpimgButM9I=";
  };

  npmDepsHash = "sha256-6+meI602VKIzqunTOwNRLZOO7/LscjNm545icc2WN0c=";

  patches = [
    ../../patches/krohnkite-unmaximize-before-tiling.patch
    ../../patches/krohnkite-stable-timer-parent.patch
    ../../patches/krohnkite-ignore-stale-driver.patch
    ../../patches/krohnkite-guard-stale-shortcuts.patch
    ../../patches/krohnkite-layout-directional-focus.patch
    ../../patches/krohnkite-t3-quake.patch
    ../../patches/krohnkite-live-reload.patch
    ../../patches/krohnkite-stop-cleanup.patch
  ];

  dontWrapQtApps = true;

  nativeBuildInputs = [
    kdePackages.kpackage
    kdePackages.kwin
    zip
  ];

  npmBuildScript = "tsc";

  installPhase = ''
    runHook preInstall

    substituteInPlace Makefile --replace-fail '7z a -tzip' 'zip -r'
    make \
      KWINPKG_FILE=krohnkite.kwinscript \
      PROJECT_REV=${finalAttrs.version} \
      PROJECT_VER=${finalAttrs.version} \
      krohnkite.kwinscript
    kpackagetool6 --type=KWin/Script --install=krohnkite.kwinscript --packageroot=$out/share/kwin/scripts

    runHook postInstall
  '';

  meta = {
    description = "Dynamic tiling extension for KWin 6";
    homepage = "https://codeberg.org/anametologin/Krohnkite";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
})
