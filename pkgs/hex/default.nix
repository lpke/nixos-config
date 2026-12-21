{
  lib, stdenv, fetchurl, binutils, makeWrapper, symlinkJoin, coreutils, util-linux, jq,
  openssl, libxkbcommon, vulkan-loader, alsa-lib, alsa-plugins, pipewire,
  wayland, fontconfig, libxcb, libx11, libxcursor, libxi, libva,
  curl, wl-clipboard, wtype, ffmpeg,
}:

let
  # The original executable and later in-app updates use nix-ld.
  libraries = lib.makeLibraryPath [
    stdenv.cc.cc.lib openssl libxkbcommon vulkan-loader alsa-lib
    wayland fontconfig libxcb libx11 libxcursor libxi pipewire libva
  ];
  alsaPlugins = symlinkJoin {
    name = "hex-alsa-plugins";
    paths = [ "${pipewire}/lib/alsa-lib" "${alsa-plugins}/lib/alsa-lib" ];
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "hex";
  version = "3.9.1";

  src = fetchurl {
    url = "https://github.com/anomalyco/hex/releases/download/v${finalAttrs.version}/hex-${finalAttrs.version}-linux-x64.deb";
    hash = "sha256-Xvvbdnp/qwwHMW8J1jee6PBk/ytiqPV9Hm/dqeH3Owk=";
  };

  nativeBuildInputs = [ binutils makeWrapper ];
  # Keep the upstream executable byte-for-byte intact for Hex's updater.
  dontPatchELF = true;
  dontStrip = true;
  dontUnpack = true;
  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    ar p "$src" data.tar.gz | tar -xz -C "$out" --strip-components=2 ./usr
    substituteInPlace "$out/share/applications/anomaly.hex.desktop" \
      "$out/lib/systemd/user/hex.service" --replace-fail /usr/bin/hex "$out/bin/hex"
    mkdir -p "$out/libexec"
    mv "$out/bin/hex" "$out/libexec/hex"
    substitute ${./launcher.sh} "$out/bin/hex" \
      --replace-fail @seed@ "$out/libexec/hex" \
      --replace-fail @version@ "$version" \
      --replace-fail @flock@ "${lib.getExe' util-linux "flock"}" \
      --replace-fail @jq@ "${lib.getExe jq}"
    chmod +x "$out/bin/hex"
    wrapProgram "$out/bin/hex" \
      --prefix LD_LIBRARY_PATH : ${libraries} \
      --prefix PATH : ${lib.makeBinPath [ coreutils curl wl-clipboard wtype ffmpeg ]} \
      --set RUNE_TEXT_SCALE 1.1 \
      --set ALSA_PLUGIN_DIR ${alsaPlugins}
    runHook postInstall
  '';

  meta = {
    description = "Local voice dictation for the desktop";
    homepage = "https://github.com/anomalyco/hex";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "hex";
  };
})
