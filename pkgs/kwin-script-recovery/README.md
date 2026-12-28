# KWin script recovery

Inactive native effect used on demand by `krohnkite recover`. It destroys and
recreates KWin's scripting engine, clearing JavaScript callbacks left behind by
older scripts without closing applications or restarting the compositor.

The current tiler is loaded explicitly before normal script discovery. The
compositor inherited immutable Nix data paths at login; recovery also puts the
current system data path first for later enables. Other enabled KWin scripts
restart too. KWin 6.8 owns the engine itself, so this needs `Workspace::resetScripting()`
from `patches/kwin-reset-scripting.patch`. The plugin does not build or load without it.
