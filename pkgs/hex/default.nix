{
  lib, stdenv, fetchurl, binutils, autoPatchelfHook, makeWrapper, symlinkJoin,
  openssl, libxkbcommon, vulkan-loader, alsa-lib, alsa-plugins, pipewire,
  wayland, fontconfig, libxcb, libx11, libxcursor, libxi, libva,
  curl, wl-clipboard, wtype, ffmpeg,
}:

let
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

  nativeBuildInputs = [ binutils autoPatchelfHook makeWrapper ];
  buildInputs = [ stdenv.cc.cc.lib openssl libxkbcommon vulkan-loader alsa-lib ];
  # Hex opens the desktop and capture libraries on demand.
  runtimeDependencies = [ wayland fontconfig libxcb libx11 libxcursor libxi pipewire libva ];
  dontUnpack = true;
  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    ar p "$src" data.tar.gz | tar -xz -C "$out" --strip-components=2 ./usr
    substituteInPlace "$out/share/applications/anomaly.hex.desktop" \
      "$out/lib/systemd/user/hex.service" --replace-fail /usr/bin/hex "$out/bin/hex"
    wrapProgram "$out/bin/hex" \
      --prefix PATH : ${lib.makeBinPath [ curl wl-clipboard wtype ffmpeg ]} \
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
