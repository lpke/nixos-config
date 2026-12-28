{ pkgs }: kwin:
assert kwin.version == "6.8.4";
kwin.overrideAttrs (old: {
  pname = "kwin-pointer-warp-scale";
  patches = (old.patches or []) ++ [
    ./kwin-pointer-warp-scale.patch
    ../../patches/kwin-skip-deleted-focus.patch
    ../../patches/kwin-reset-scripting.patch
  ];
  buildInputs = (old.buildInputs or []) ++ [ pkgs.kdePackages.kwayland pkgs.kdePackages.kpipewire ];
  nativeCheckInputs = (old.nativeCheckInputs or []) ++ [ pkgs.dbus pkgs.xwayland ];
  cmakeFlags = (old.cmakeFlags or []) ++ [ "-DBUILD_TESTING=ON" ];
  postPatch = (old.postPatch or "") + ''
    substituteInPlace CMakeLists.txt --replace-fail 'add_subdirectory(autotests)' 'add_subdirectory(autotests EXCLUDE_FROM_ALL)'
    # The installed core/renderloop_p.h includes this header, but KWin does not install it.
    substituteInPlace src/CMakeLists.txt --replace-fail 'utils/orientationsensor.h' 'utils/orientationsensor.h utils/precisetimer.h'
  '';
  postBuild = (old.postBuild or "") + ''
    cmake --build . --target testPointerConstraints testActivation --parallel "$NIX_BUILD_CORES"
  '';
  doCheck = true;
  checkPhase = ''
    runHook preCheck
    export XDG_RUNTIME_DIR="$TMPDIR/pb473-test-runtime"
    mkdir -p "$XDG_RUNTIME_DIR"
    chmod 700 "$XDG_RUNTIME_DIR"
    mkdir -p /tmp/.X11-unix
    chmod 1777 /tmp/.X11-unix
    dbus-run-session --config-file=${pkgs.dbus}/share/dbus-1/session.conf -- ./bin/testPointerConstraints
    dbus-run-session --config-file=${pkgs.dbus}/share/dbus-1/session.conf -- ./bin/testActivation
    runHook postCheck
  '';
})
