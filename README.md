# zeroos-shell

The ZeroOS desktop shell, built **on KDE Plasma 6.8**, not beside it (decision OS-38 in the design repository's `docs/os/13-decisions.md`; component map in `docs/os/05-desktop-and-display.md`, section "The ZeroOS shell"). Licensed Apache-2.0 (OS-35).

**Status: Phases 2 (desktop foundation) and 3 (Spaces and windows) run in the test session; not yet in the image.** Tested in a headless Plasma 6.8.3 session (`dev/smoke.sh`, see below) on 2026-11-22:

| Part | State |
|---|---|
| Theme: colour scheme, Plasma style, wallpaper, ZeroOS mark, look-and-feel `org.zeroos.desktop` | Applied; panels, popups and applications use it |
| Status bar: launcher, ZeroAI pill, CPU/RAM/GPU/VRAM chips, tray, clock | Renders with live values; the pill turns from grey to violet when `org.zeroos.ZeroAI` appears on the bus |
| GPU chip (OS-40) | Helper checked on the host (reads `runtime_status`, then NVML only when awake); inside the box `nvidia-smi` is absent, so the chip shows "—" |
| Navigation spine, collapsed | Renders with the active state; Spaces opens Overview and Activity opens the Processes page |
| Navigation spine, expanded popup | Not yet verified: the headless session has no pointer input to open it |
| Dock | Renders the launchers and running applications |
| Network and battery icons | Not verifiable in the box (no NetworkManager or UPower); Plasma's own tray shows them on a real session |
| Spaces (OS-39): `zeroos-shell-firstrun` names desktop 1 "Home" and creates Development, Research, Creative, Personal once | `dev/tests/phase3.sh` passes: names correct, a second run changes nothing. In a real session it runs from autostart; the bare test session runs it directly |
| Spaces indicator in the status bar | Follows the current Space (Home, then Development) |
| Layout engine (KWin script `org.zeroos.layouts`, on by default): Split, Grid, Overlap; presets Traditional, Organized, Connected | `phase3.sh` passes on real Konsole, Kate and Dolphin windows: Split side by side, Grid without overlap, a connected pair minimises and restores together while a third window stays, Organized re-grids when a window opens |
| Two displays | `OUTPUTS=2 TESTS=multimonitor dev/smoke.sh` passes: Split arranges only inside the active display; the other display's windows do not move |
| Layout engine popup buttons | Not yet verified with a pointer; they invoke the same KWin shortcuts the tests call |
| Panels on several displays (OS-42) | A status bar on every display (the tray only on the first); spine and dock on the first. Checked with two virtual displays. A display plugged in later gets no bar until the layout is reapplied |

The image (`zeroos-image`) still ships stock Aurora Plasma; installing this repository into it is a later step.

## What goes where

| Design component | Plasma mechanism | Directory |
|---|---|---|
| Visual identity | Global theme: colour scheme, Plasma style, window decoration, wallpaper | `theme/` |
| Ambient status bar | Top panel with ZeroOS plasmoids; figures from `ksystemstats`; the dGPU is read only while it is already awake (OS-40) | `plasmoids/org.zeroos.zeroai/`, `org.zeroos.spaces/`, `org.zeroos.resources/`, `org.zeroos.layoutengine/` |
| Navigation spine | Vertical panel with a ZeroOS plasmoid (Home, Spaces, Library, Activity, System, Settings) | `plasmoids/org.zeroos.spine/` |
| Dock | Panel with the icons-only task manager | `theme/look-and-feel/…/layouts/` |
| Spaces | Five named KWin virtual desktops (OS-39), created on first login | `session/` |
| Adaptive windows | KWin's own snapping and tiling, plus the `org.zeroos.layouts` script | `kwin/scripts/` |
| Intent surface | KRunner styling and a ZeroAI runner: Plasma actions only until the core exists (AG-35) | `krunner/` (planned) |
| Settings | System Settings pages stored in KConfig | `kcm/` (planned) |
| Panel layout | The look-and-feel's layout script | `theme/look-and-feel/…/layouts/` |

Zero's body (`zeroai-avatar`) and the overlay live in the ZeroAI repository, not here (docs/agent/02 and 06).

## Rules

- Every figure shown comes from a system source; no mock values.
- Nothing here approves anything or runs shell commands; consequential actions belong to ZeroAI's approval path (AG-06).
- The desktop keeps working when ZeroAI is absent: every ZeroAI element says "unavailable".

## Development environment (OS-41)

A Fedora 45 distrobox with Plasma 6.8 development packages and Rust, tested in a nested `kwin_wayland` window on the Ubuntu host.

```bash
dev/create-box.sh          # once: creates the 'zeroos-dev' box (needs podman and distrobox)
dev/smoke.sh               # headless test: installs, applies the look-and-feel, screenshots build/smoke/desktop.png
ACTIONS=1 dev/smoke.sh     # also exercises the spine's commands and the ZeroAI pill, with screenshots
TESTS=phase3 dev/smoke.sh  # Spaces and layout engine on real windows; results in build/smoke/phase3.log
OUTPUTS=2 TESTS=multimonitor dev/smoke.sh   # two virtual displays
dev/nested-plasma.sh       # an interactive nested Plasma window on the host (install first, see the script)
```

The test session uses its own config, data and cache folders under `~/.cache/zeroos-nested/`, never the host's. A bare session lacks what `startplasma` sets, so the scripts add the look-and-feel's `kdedefaults` layer to `XDG_CONFIG_DIRS` and set `QT_QPA_PLATFORMTHEME=kde`. `tools/make-colors.py` and `tools/make-wallpaper.py` regenerate the colours and the wallpaper.
