# org.zeroos.dock: the dock

The bottom row of the first display: the Today button, the current Space's pinned applications,
the current Space's open windows, and the Ask ZeroAI input. Design:
`ZeroOS/docs/os/components/zeroos-dock.md`, version 1 (OS-42, OS-202, OS-203, OS-204, OS-228).
Status: aligned, with the private Personal input still waiting (below).
Maintainer: the owner ([MAINTAINERS.md](../../MAINTAINERS.md)).

## Behaviour

| Space | Pinned (first installed desktop file of each slot) | Input |
|---|---|---|
| 1 Home | Dolphin; Firefox | Ask ZeroAI… |
| 2 Development | VS Code (`code`, `com.visualstudio.code`); Konsole; Firefox | Ask ZeroAI… |
| 3 Research | Firefox; Konsole; ONLYOFFICE (`org.onlyoffice.desktopeditors`, `onlyoffice-desktopeditors`) | Ask ZeroAI… |
| 4 Creative | Firefox; Artcraft (`ai.artcraft.app`, `ArtCraft`: the likely Flatpak and RPM desktop names of storytold/artcraft, to confirm on an installed copy, V-SH70) | Ask ZeroAI… |
| 5 Personal | none: only the input, centred | Ask ZeroAI privately… (not available yet) |

Firefox is `org.mozilla.firefox` (the image's Flatpak, OS-161) or `firefox`. A slot whose
applications are not installed is left out. As in Plasma's task manager, a pinned application
with a window on the Space shows in the windows group, with a running mark (wider and in the
accent colour for the active window); a click raises a window, a click on the active window
minimises it, a click on a pinned application starts it.

The input takes up to 2,000 characters. Enter calls `org.zeroos.zeroai.Intent1.Ask(s)` on
`/org/zeroos/zeroai/Intent` of `org.zeroos.zeroai.Session1` (zeroai-session section 18, AG-286):
the overlay opens with the text filled in and nothing is sent until you press Enter there. The
input then empties. Escape empties it. Without Zero's session it reads "ZeroAI off" and is off.
If the session gives no answer within 2 s, or an error, the text stays and "Could not open
ZeroAI" shows under it.

The **Today** button opens or closes the Today hub of the first display's status bar: one fixed,
read-only script asks Plasma for the hub's applet id, then Plasma's own "activate widget"
shortcut toggles it, as Meta+W does. Waiting: the **Personal** input stays off until
`zeroai-session`'s `Ask` takes an incognito argument (OS-204, a revision of the agent layer).

## How

Plasma's task model (`org.kde.taskmanager`) with `filterByVirtualDesktop` on the current Space
and the Space's launchers; a desktop file that is missing still gets a name but no app id, so
only rows with an app id count as installed. Applications start with `requestNewInstance`
(through KIO, never a shell). D-Bus through Plasma's QML D-Bus module. The current Space is read
when a change arrives, not from a binding. One log line per refresh
(`zeroos-dock: space N pinned … windows N`) feeds the test. No file is written; no command
(OS-64).

## Test

`TESTS=dock dev/smoke.sh`: QML errors, V-SH17, each Space's pinned list (V-SH74), Konsole's window
on Development and not on Home (V-SH73 window part), and screenshots with and without a stand-in
session. Typing into the input and clicking icons need a pointer and a keyboard
(`dev/nested-plasma.sh`).
