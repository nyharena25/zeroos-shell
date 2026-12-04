# org.zeroos.overview: the Workspaces overview

A full-screen view of the five Spaces, opened by Meta+O, the spine's Spaces entry or the Space
name in the status bar. Design: `ZeroOS/docs/os/components/zeroos-overview.md`, version 1
(OS-199, OS-212, OS-231). Status: aligned. Maintainer: the owner ([MAINTAINERS.md](../../MAINTAINERS.md)).

## Behaviour

- Header "Workspaces · 5 Spaces · Keys Meta+1–5", a ZeroAI button (opens Zero's overlay through
  `Intent1.Ask("")` until the Zero app exists; off without Zero's session) and Close (or Escape).
- One card per Space: number and name, "Active" or its key, a 16:10 preview of its windows (live
  PipeWire thumbnails when the compositor gives them, otherwise each window drawn as a rectangle
  with its icon, placed by its geometry), a caption, a privacy note and the Space's layout preset
  (read from `~/.config/zeroos-layoutsrc`, never written).
- **Personal's preview is always blurred** (OS-231).
- A click on a card switches to that Space (KWin's "Switch to Desktop N") and closes the view.

Captions and notes (fixed in the package): Home "Desktop and Zero", Development "Code and
terminals", Research "Sources and notes", Creative "Artcraft", Personal "Private desk" with
"Private · blurred here"; the others "Standard". KWin's own Overview effect stays on its own
shortcut.

## How

The applet sits in the first display's status bar with no width and holds Meta+O; activating it
shows a `Window` on the LayerShell overlay layer, anchored to every edge of the active display,
with exclusive keyboard focus (V-SH87). The spine and the Space name find the applet with one
fixed, read-only `evaluateScript` and fire Plasma's "activate widget" shortcut; without the applet
they open KWin's Overview. Windows come from Plasma's task model; thumbnails from
`ScreencastingRequest` and `PipeWireSourceItem`, only while the view is open. No command (OS-64).

## Test

`TESTS=overview dev/smoke.sh`: QML errors, V-SH17, Meta+O in the bar, open and close through the
"activate widget" route with Konsole on Development (screenshots). Clicking a card and Escape
need a pointer and a keyboard.
