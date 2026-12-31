{ ... }:
{
  # Plasma publishes its display scale to GTK as a font DPI. On native Wayland,
  # Electron applies that on top of the compositor's own per-monitor scale, so
  # the app renders larger than its extension in Helium (see browser/helium.nix).
  #
  # The switch goes in the app's entry point rather than the launcher because
  # 1Password-BrowserSupport starts the app binary directly.
  nixpkgs.overlays = [
    (final: previous: {
      _1password-gui = previous._1password-gui.overrideAttrs (old: {
        nativeBuildInputs = old.nativeBuildInputs ++ [ final.asar ];

        postInstall = (old.postInstall or "") + ''
          resources=$out/share/1password/resources
          asar extract $resources/app.asar app
          unpacked=$(cd $resources/app.asar.unpacked && find . -type f -printf '%P\n' | paste -sd,)

          sed -i '1i require("electron").app.commandLine.appendSwitch("force-device-scale-factor", "1");' app/main.js

          rm -r $resources/app.asar $resources/app.asar.unpacked
          asar pack app $resources/app.asar --unpack "{$unpacked}"
        '';
      });
    })
  ];
}
