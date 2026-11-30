# org.zeroos.layouts: the layout engine

A KWin script that arranges windows on request and decides what happens to new windows, without
ever taking control away: every window can still be moved and resized by hand. Design:
`ZeroOS/docs/os/components/zeroos-layouts.md` (OS-38, OS-70, OS-126). Status: aligned for presets
(PR #5); enabled by default (`EnabledByDefault`). Maintainer: the owner ([MAINTAINERS.md](../../../MAINTAINERS.md)).

## Patterns (arrange the current Space once)

| Pattern | Shortcut | Effect |
|---|---|---|
| Split | Meta+Alt+S | The two front windows side by side on the active display |
| Grid | Meta+Alt+G | Every arrangeable window of the Space in a grid, no overlap |
| Overlap | Meta+Alt+O | Windows cascaded, the front one stays in front |

Only normal, movable, resizable, visible windows on the current Space and the active display are
arranged; an 8-pixel gap separates them.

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
