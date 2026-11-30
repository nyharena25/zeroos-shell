# org.zeroos.spine: navigation spine

Vertical-panel plasmoid on the first display with six entries. Design:
`ZeroOS/docs/os/components/zeroos-spine.md`, version 2 (OS-74, OS-188). Status: aligned.
Maintainer: the owner ([MAINTAINERS.md](../../MAINTAINERS.md)).

## Behaviour

Collapsed it is an icon rail; the arrow at the top opens a popup with titles and subtitles. Home is
highlighted while desktop 1 is current.

| Entry | Opens | Route |
|---|---|---|
| Home | Desktop 1 | kglobalaccel `invokeShortcut("Switch to Desktop 1")` on `/component/kwin` |
| Spaces | KWin's Overview | `invokeShortcut("Overview")` on `/component/kwin` |
| Library | Dolphin in the home folder | `org.freedesktop.FileManager1.ShowFolders` (Dolphin is started on demand) |
| Activity | System Monitor, Processes page | `invokeShortcut("processes")` on `/component/org_kde_plasma_systemmonitor_desktop` |
| System | System Monitor, Overview page | `invokeShortcut("overview")` on the same component |
| Settings | System Settings | `KCMLauncher.openSystemSettings("")` (`org.kde.kcmutils`) |

## How

D-Bus calls go through Plasma's QML D-Bus module; no command and no ZeroOS service (OS-64,
OS-188). System Monitor's pages are actions of its own desktop entry, which kglobalaccel registers
because the entry declares a global shortcut (Meta+Esc); V-SH22 checks that in every image.
`ShowFolders` is sent without an explicit signature: with `"ass"` the module sent `ss` and the
call failed. A failed call is logged to the journal.

## Test

`TESTS=spine dev/smoke.sh`: QML errors, V-SH17, V-SH22, and the Activity and Library routes.
Clicking every entry with a pointer (V-SH21) is a manual check.
