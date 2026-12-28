# Wayland pointer restoration

Xwayland can release a hidden pointer while its latest position hint is still
behind a GPU-fenced surface commit. X11 applications then report their requested
coordinates while the visible desktop pointer restores an older position.

The Xwayland patch binds the optional standard `wp_pointer_warp_v1` protocol and
sends one direct restoration request when its existing warp emulator unlocks. It
uses the current callback position, the latest pointer-enter serial, the same
focused owning window and in-window bounds. Unsupported compositors keep native
behavior. Pointer locks, confinement and existing fallback hints remain upstream.

The KWin patch makes the existing protocol handler resolve its actual Xwayland
client's windows and convert surface scale before checking bounds and mapping the
point. Existing focus, serial and lock checks remain in place.

KWin 6.8 applies pointer constraints as part of surface transactions. An unlock
behind a GPU-fenced commit therefore stays locked until the fence signals, and the
old position hint is applied then. The patch ends a lock its client has already
destroyed when that client warps the pointer (`releaseDestroyedPointerLock()`), so
the warp is not refused and the stale hint cannot move the pointer afterwards.

There are no application names, device identifiers, GPU completion waits, frame
waits or sleeps. Xwayland's existing nonblocking cursor reveal timer remains
unchanged so X11 warp/show requests can arrive together. Removing that policy is
unnecessary for this correction and could reveal the old cursor before a warp.

`system/desktop/pointer-warp.nix` applies both packages and preserves NixOS's
configured Xwayland font directory. The version assertions require reviewing or
removing these patches on package upgrades. The existing Nixpkgs patches remain.

KWin builds and runs its pointer-constraint integration suite, extended with
real protocol scaling/serial/bounds checks and an X11-window dispatch regression.
The same package also applies the independent deleted-window focus correction
and runs the activation suite, documented in [directional focus](../../patches/krohnkite-focus.md).
Xwayland end-to-end testing belongs in an isolated compositor. A compiled package
or a private test plugin alone does not establish desktop correctness or latency.
The KWin 6.6.5 packages passed isolated native acceptance and software timing review
with Power Beta 4.7.3 and its 4.7.2 baseline. That review has not been repeated on
KWin 6.8.4.
The focused KWin suite passes all 15 cases, including native protocol scaling, a
warp after an unlock behind a pending commit and an actual X11-window dispatch
regression.

Protocol reference: https://wayland.app/protocols/pointer-warp-v1
Related upstream race: https://bugs.kde.org/show_bug.cgi?id=520910

Native checks on KWin 6.6.5 covered static GUI restoration under GPU load, post-visible motion,
fullscreen and fractional scale, rapid inventory gestures, static X11 confinement,
hidden grabs, window destruction and actual XKB Mouse Keys. Timing used both mouse
helpers at 30/60/160 FPS and VSync, with a varied-interval 160 FPS repeat. No game
presentation waits were added. Existing desktop sessions keep their loaded binaries;
logout/login loads the correction after activation.
