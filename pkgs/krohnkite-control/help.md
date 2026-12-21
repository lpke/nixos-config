# Krohnkite

Krohnkite automatically tiles windows. Its tray stays available when tiling is stopped.

| Command | Action |
| --- | --- |
| `krohnkite` | Open the tray and start tiling. |
| `krohnkite start` | Start tiling and restore the tray if needed. |
| `krohnkite stop` | Stop tiling, keeping the tray available. |
| `krohnkite status` | Check whether the tiler is ready. |
| `krohnkite reload` | Apply settings while keeping layout choices. |
| `krohnkite restart` | Replace the tiling script and reset layout choices. |
| `krohnkite recover` | Clear stranded callbacks by restarting all KWin scripts. |
| `krohnkite help` | Open this guide in a new terminal window. |
| `krohnkite quit` | Stop tiling and close the tray. |
| `krohnkite --help` | Print command options. |

The tray and tiling start at login. Stop lasts until Start, app launch, a tray restart or the next login. Quitting or killing the tray also stops tiling.

White means ready, grey means stopped and red indicates an error. If the status says **Not ready**, KWin has loaded the script but it failed to initialise or respond. Try **Restart**.

Reload preserves tile order, proportions and manual floating choices. Window class and title defaults apply to new windows. Restart resets layout choices. Recover restarts other enabled KWin scripts too, without closing apps or restarting the compositor.
