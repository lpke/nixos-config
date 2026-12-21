#!/usr/bin/env bash
set -euo pipefail

if (( EUID == 0 )); then
  exec @seed@ "$@"
fi

support=${HEX_APPLICATION_SUPPORT_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/hex}
current="$support/current"

# Bootstrap Hex's direct install once. Only Hex moves current after that.
if [[ ! -L $current && ! -e $current ]]; then
  (
    umask 077
    mkdir -p "$support"
    exec 9<"$support"
    @flock@ 9
    [[ ! -L $current && ! -e $current ]] || exit 0

    version_dir="versions/@version@"
    install -Dm755 @seed@ "$support/$version_dir/hex"
    @jq@ -n --arg root "$support" \
      '{app:"hex", artifact:"desktop", channel:"stable", method:"direct", root:$root}' \
      > "$support/.install.json.next"
    mv -T "$support/.install.json.next" "$support/install.json"
    ln -sT "$version_dir" "$current"
  )
fi

exec "$current/hex" "$@"
