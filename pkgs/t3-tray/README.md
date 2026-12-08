# T3 status tray

Home Manager's `user/t3-tray.nix` starts `t3-tray.service` at desktop login.
Its StatusNotifier id is `T3`. Opening T3 Controls starts the Git review
listener; Quit stops it before closing the tray, leaving the T3 desktop app
independent.

The solid ring around the original T3 glyph (`LICENSE-T3`) turns aqua when
`git-review-launcher` is ready and red when stopped or unavailable. Both icon
states are cached and republished only on state change.

The `Git review` submenu offers Start, Pause and Help, invoking
`git-review-launcher` from PATH (owned by chezmoi). Ready means its listener can
accept clicks, including while the worker is idle. Pause closes the listener
without closing open review windows. Status checks have a 12-second deadline.

`t3-tray show` starts the Git review launcher and tray; `t3-tray quit` stops
both. Failed shutdown keeps the controls available for retry.

`pkgs/tray-support/tray_icon.py` caches the SVG under
`$XDG_CACHE_HOME/tray-icons` and passes its absolute path as `QIcon.name()` so
Plasma renders it natively at panel scale. Three nonbreaking spaces reserve a
font-scaled gutter before the submenu arrow.

## Checks

```sh
python3 -B pkgs/t3-tray/test_trays.py
python3 -B pkgs/tray-support/test_sni.py
```
