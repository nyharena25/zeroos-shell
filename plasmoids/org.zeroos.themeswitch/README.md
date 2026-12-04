# org.zeroos.themeswitch: the theme switcher

Shows a swatch and the short name of the current ZeroOS theme (Carbon, Alabaster, Arctic,
Obsidian) in the status bar. A click or Meta+T opens System Settings on its Global Theme page.
Design: `ZeroOS/docs/os/components/zeroos-status-bar.md` version 2, section 17, and
`zeroos-theme.md` section 17.3 (OS-199, OS-211, OS-224). Status: aligned. Maintainer: the owner
([MAINTAINERS.md](../../MAINTAINERS.md)).

## Why it opens a page instead of switching

Plasma 6.8 offers no interface that applies a global theme without running a program, and no
ZeroOS plasmoid runs programs (OS-64). The probe V-SH60 (2026-12-04) found none on D-Bus or in
QML, so the theme design's fallback applies: the switcher opens the page where the owner picks.

## How it knows the current theme

It compares the background colour of the current Plasma style with the four ZeroOS styles
(`#13161e`, `#ffffff`, `#141e2c`, `#181628`). Any other style shows "Theme" with a grey swatch.

## Settings, files, errors

No settings, no files written, nothing stored. If System Settings is missing, nothing opens and
KCMLauncher writes the error to the journal.

## Test

`TESTS=status-bar dev/smoke.sh` checks that it loads without QML errors and contains no command
engine (V-SH17).
