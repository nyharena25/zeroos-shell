# org.zeroos.layoutengine: layout control

Status-bar plasmoid that drives the `org.zeroos.layouts` KWin script and keeps each Space's
preset. Designs: `ZeroOS/docs/os/components/zeroos-status-bar.md` and `zeroos-layouts.md`
(OS-73, OS-126, V-SH55). Status: aligned. Maintainer: the owner ([MAINTAINERS.md](../../MAINTAINERS.md)).

## Behaviour

- The chip shows a grid icon and the current Space's preset name (status bar version 2); a click
  opens a popup with the three presets (Traditional, Organized, Connected), the
  "arrange now" patterns (Split, Grid, Overlap, Master-Stack, Focus) and "Connect or disconnect the active window".
- The checked preset is the current Space's saved preset; choosing one saves it for that Space.
  Choosing Organized also arranges the Space once.
- On every Space change, at start and when KWin reappears on the bus, the plasmoid sends the
  current Space's saved preset to the script; a Space with nothing saved uses Traditional.

## How

- Calls the script's shortcuts ("ZeroOS Preset Traditional", "ZeroOS Grid", …) with
  `invokeShortcut` on `/component/kwin` through Plasma's QML D-Bus module; no command (OS-64).
  Shortcut names are fixed English, never translated.
- KWin scripts can read but not write configuration, so the presets live in
  `~/.config/zeroos-layoutsrc`, group `[Presets]`, one key per Space id (KWin's desktop UUID)
  (docs/api/README.md). The file is shared by the plasmoid's instances on every display (OS-42);
  each re-reads it before use, so all displays agree.
- The Space id is read at call time: inside `onCurrentDesktopChanged` a property binding would
  still hold the previous Space.

## Test

`TESTS=bar-controls dev/smoke.sh`: QML errors, no command engine, and V-SH55's read side (a
saved `organized` reaches the script on entering its Space; `traditional` on a Space without a
saved preset). Pointer clicks (V-SH12) and a real restart and login stay manual.
