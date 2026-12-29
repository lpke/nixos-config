{ lib, buildNpmPackage, src, kdePackages, zip }:

# ktile keeps the Krohnkite identity for KWin settings, shortcuts and controls.
buildNpmPackage (finalAttrs: {
  pname = "krohnkite";
  version = "0.9.9.2";
  inherit src;

  npmDepsHash = "sha256-6+meI602VKIzqunTOwNRLZOO7/LscjNm545icc2WN0c=";

  dontWrapQtApps = true;

  nativeBuildInputs = [
    kdePackages.kpackage
    kdePackages.kwin
    zip
  ];

  npmBuildScript = "tsc";

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    node --test test/*.test.cjs
    runHook postCheck
  '';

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
    description = "ktile, a Krohnkite fork for KWin 6";
    homepage = "https://github.com/lpke/ktile";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
})
