# Krohnkite controls

Launch **Krohnkite** or run `krohnkite start` to start tiling and its tray. Both start at login. `stop` keeps the tray available. `quit` closes both. `help` opens the guide in Neovim.

- **White** means the script answered the readiness check. The tray checks over D-Bus without launching a process. `krohnkite status` runs the same check.
- **Grey** means stopped. Stop survives KWin reconfiguration. Relaunching the app or restarting the tray starts tiling again.
- **Red** means an error. **Not ready** means KWin loaded the script but it failed to initialise or answer. Try **Restart**.

The tray service also stops tiling if the tray dies. Stopping restores borders and stacking flags owned by tiling. Ignored windows keep their maximisation state. T3 Quake checks whether the script is loaded before borrowing a window.

`reload` preserves tile order, proportions and manual floating choices. Class and title rules affect new windows. Desktop, activity and dock structure changes need `restart`.

`restart` checks for missing files before stopping the active script. It loads a fresh copy and resets runtime layout choices. If startup fails, it can restore a previously acknowledged copy when available.

`recover` clears orphaned callbacks by resetting all KWin scripts while keeping apps and the compositor alive. The native recovery plugin loads the installed tiler and refreshes inherited Nix data paths. Compositor binary updates still need a new session.

## Tests

Build this package for isolated Qt and fake D-Bus tests. The [ktile](https://github.com/lpke/ktile) build runs the compiled tiler tests. See [directional focus](../../patches/krohnkite-focus.md) for the integration checks.

`patches/krohnkite-focus-headless.py --package <tiler>` uses a private compositor. Set `KROHNKITE_CONTROL` to the built CLI for restart and rollback checks. Add `KROHNKITE_SERVICE_CHECK=1` for temporary-service stop, relaunch and SIGKILL checks.
