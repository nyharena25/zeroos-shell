# org.zeroos.zeroai: the ZeroAI pill

Status-bar plasmoid that says whether Zero's session is running. Design:
`ZeroOS/docs/os/components/zeroos-status-bar.md` (OS-65, OS-73; route OS-186). Status: aligned.
Maintainer: the owner ([MAINTAINERS.md](../../MAINTAINERS.md)).

## Behaviour

| Bus name `org.zeroos.zeroai.Session1` | Pill | Tooltip | Popup |
|---|---|---|---|
| No owner | Grey dot, "ZeroAI off" | "ZeroAI off" | "ZeroAI is off. The desktop works without it." |
| Owned (Zero's session, AG-133) | Highlight dot, "ZeroAI" | "Core unavailable" | "Zero's session is running; the core is not available yet." |

The popup's "Open intent surface" button opens KRunner through `org.kde.krunner.App.display`.
Until phase P2 the pill only watches a name; it calls nothing in Zero's session (OS-65).

## How

`DBusServiceWatcher` and `SessionBus.asyncCall` from Plasma's QML D-Bus module
(`org.kde.plasma.workspace.dbus`, V-SH14). No command, no executable engine (OS-64). A failed
KRunner call is logged to the journal with D-Bus's error message.

## Test

`TESTS=zeroai-pill dev/smoke.sh`: checks for QML errors, then screenshots the pill without and with
a test process owning the bus name (`zeroai-absent.png`, `zeroai-present.png`).
