# org.zeroos.spine: navigation spine

Vertical-panel plasmoid on the first display with five entries. Design:
`ZeroOS/docs/os/components/zeroos-spine.md`, version 3 (OS-74, OS-188, OS-199, OS-200, OS-201,
OS-225). Status: aligned.
Maintainer: the owner ([MAINTAINERS.md](../../MAINTAINERS.md)).

## Behaviour

Collapsed it is a 46 px icon rail; the arrow at the top, or Meta+S, opens a popup with titles and
subtitles. Home is highlighted while desktop 1 is current. On the Creative and Personal Spaces
the spine hides: its panel switches to auto-hide, so it comes back only while the pointer touches
the left edge; on the other Spaces it is shown again.

| Entry | Opens | Route |
|---|---|---|
| Home | Desktop 1 | kglobalaccel `invokeShortcut("Switch to Desktop 1")` on `/component/kwin` |
| Spaces | The Workspaces overview (`org.zeroos.overview`); KWin's Overview when that applet is missing | One fixed `evaluateScript` finds the applet, then `invokeShortcut("activate widget N")` on `/component/plasmashell` |
| Library | Dolphin in the home folder | `org.freedesktop.FileManager1.ShowFolders` (Dolphin is started on demand) |
| System Monitor | System Monitor, Overview page (pulse icon) | `invokeShortcut("overview")` on `/component/org_kde_plasma_systemmonitor_desktop` |
| Settings | System Settings | `KCMLauncher.openSystemSettings("")` (`org.kde.kcmutils`) |

## How

D-Bus calls go through Plasma's QML D-Bus module; no command and no ZeroOS service (OS-64,
OS-188). System Monitor's pages are actions of its own desktop entry, which kglobalaccel registers
because the entry declares a global shortcut (Meta+Esc); V-SH22 checks that in every image.
`ShowFolders` is sent without an explicit signature: with `"ass"` the module sent `ss` and the
call failed. A failed call is logged to the journal.

Hiding per Space: on every Space change the plasmoid sends one of two fixed scripts to
`org.kde.PlasmaShell.evaluateScript`, setting `hiding` of the panel that holds the spine to
`autohide` (Spaces 4 and 5) or `none` (others), and never sends the same mode twice in a row
(V-SH68). The current Space is read when the change arrives, not from a binding, which would still
hold the previous Space. `evaluateScript` could change any part of the desktop; the spine only ever
sends these two texts.

## Test

`TESTS=spine dev/smoke.sh`: QML errors, V-SH17, V-SH22, the five entries and the System Monitor
and Library routes (V-SH67), and the panel hidden on Spaces 4 and 5 and shown on 1 to 3 (V-SH68).
Clicking every entry with a pointer (V-SH21) is a manual check.
