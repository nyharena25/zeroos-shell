# org.zeroos.layouts: the layout engine

A KWin script that arranges windows on request and decides what happens to new windows, without
ever taking control away: every window can still be moved and resized by hand. Design:
`ZeroOS/docs/os/components/zeroos-layouts.md` version 2 (OS-38, OS-70, OS-126, OS-142, OS-227). Status: aligned for presets
(PR #5); enabled by default (`EnabledByDefault`). Maintainer: the owner ([MAINTAINERS.md](../../../MAINTAINERS.md)).

## Patterns (arrange the current Space once)

| Pattern | Shortcut | Effect |
|---|---|---|
| Split | Meta+Alt+S | The two front windows side by side on the active display |
| Grid | Meta+Alt+G | Every arrangeable window of the Space in a grid, no overlap |
| Overlap | Meta+Alt+O | Windows cascaded, the front one stays in front |
| Master-Stack | Meta+Alt+M | The front window on the left at the Space's ratio, the others stacked on the right |
| Focus | Meta+Alt+F | The active window centred at 75 % of the area |

Only normal, movable, resizable, visible windows on the current Space and the active display are
arranged; a 6-pixel gap separates them and the work-area edge.

Master-Stack's ratio is the main window's share of the width, read for the current Space each time
the pattern runs: Development 68/32, Research 58/42, every other Space 65/35. The image ships the
ratios in `/etc/xdg/kwinrc` (from `spaces/kwinrc`), group `[Script-org.zeroos.layouts]`, one key
per Space id, for example `MasterRatio_5a3f6b10-0000-4000-8000-000000000002=0.68`. To change one,
put the same key in `~/.config/kwinrc` (0.2 to 0.8; anything else means 0.65) and reconfigure KWin
or log in again. There is no ratio control in the bar in version 2.

## Presets (what happens to new windows)

| Preset | Effect | Shortcut name |
|---|---|---|
| Traditional (default) | Nothing | "ZeroOS Preset Traditional" |
| Organized | The Space re-grids when a window opens or closes | "ZeroOS Preset Organized" |
| Connected | New windows join the Space's group | "ZeroOS Preset Connected" |

The preset shortcuts have no default key. Setting a preset never moves windows by itself; the
status bar's layout control saves one preset per Space and sends it on every Space change
(OS-126, see `plasmoids/org.zeroos.layoutengine/`).

## Groups

Meta+Alt+C adds the active window to the Space's group or removes it. Activating a member raises
the whole group; minimising or restoring one does the same to the others. Groups live in memory and
are lost when KWin restarts or at a new login.

## How

`registerShortcut` for every action, `workspace` signals for windows added, removed and activated,
`console.log` lines prefixed `zeroos-layouts:` (visible in KWin's log, used by the tests). KWin
scripts can read their configuration but not write it, which is why the presets are saved by the
plasmoid.

## Test

`TESTS=phase3 dev/smoke.sh` (patterns, groups, Organized on real windows),
`OUTPUTS=2 TESTS=multimonitor dev/smoke.sh` (patterns stay on the active display) and
`TESTS=bar-controls dev/smoke.sh` (presets re-sent per Space).
