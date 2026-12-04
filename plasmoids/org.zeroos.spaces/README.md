# org.zeroos.spaces: Spaces indicator

Status-bar plasmoid with one dot per Space and the current Space's number and name; with the
setting `role=brand` the same package draws the ZeroOS button. Design:
`ZeroOS/docs/os/components/zeroos-status-bar.md` version 2 (OS-39, OS-73, OS-212, OS-221, OS-224).
Status: aligned.
Maintainer: the owner ([MAINTAINERS.md](../../MAINTAINERS.md)).

## Behaviour

- One dot per KWin virtual desktop; the current one is wider and in the highlight colour.
- Click a dot: switch to that Space. Scroll over the indicator: next or previous Space.
- Hover a dot: the Space's name.
- The current Space's number and name follow the dots ("1 / Home"); click them for the Workspaces
  overview (`org.zeroos.overview`, found with one fixed `evaluateScript`, opened through Plasma's
  "activate widget" shortcut); without that applet, KWin's Overview effect (design section 17.4).
- With `role=brand` (`contents/config/main.xml`, group `General`, default `spaces`; any other
  value counts as `spaces`): the ZeroOS mark and "ZeroOS"; a click switches to Home. The panel
  layout adds one instance in each role.

## How

Reads Plasma's `VirtualDesktopInfo` (task manager module). Switching invokes KWin's own
shortcuts ("Switch to Desktop N", "Switch to Next Desktop", "Switch to Previous Desktop") with
`invokeShortcut` on kglobalaccel's `/component/kwin`, through Plasma's QML D-Bus module; no command
(OS-64). A failed call is logged to the journal.

## Test

`TESTS=bar-controls dev/smoke.sh`: QML errors, no command engine (V-SH17), and the Space-switch
route. Clicking the dots with a pointer is a manual check (V-SH12).
