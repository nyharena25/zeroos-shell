# org.zeroos.today: the Today hub

In the status bar it is the clock and the notification bell; a click, Meta+W or the dock's Today
button opens the hub. Design: `ZeroOS/docs/os/components/zeroos-today.md`, version 1 (OS-199,
OS-205, OS-206, OS-229, OS-235 to OS-237). Status: aligned; the ZeroAI Active Task card waits for
the core (P2). Maintainer: the owner ([MAINTAINERS.md](../../MAINTAINERS.md)).

## Behaviour

- **Bar:** `Fri, Dec 4  20:38` and a bell with an accent dot while notifications are unread. The
  clock lives in this plasmoid (second option of V-SH65), so Plasma's own clock and bell are not
  in the bar; the tray keeps its notifications item hidden.
- **Popup:** as tall as the screen allows; width from the setting `width` (default 720 px, S/M/L
  = 400/720/1100, at least 340), or by dragging the popup's edge as with any Plasma popup; one
  column below 600 px.
- **Agenda:** today's events from `~/.local/share/zeroos/agenda.ics` through `org.zeroos.files`:
  all-day events first, then times; the next event that has not started is in bold with an
  accent bar. Messages: "No calendar…" (no file), "Calendar file could not be read" (too large or
  not iCalendar), "Nothing today".
- **Tasks:** `~/.local/share/zeroos/tasks.json` through `org.zeroos.files`: tick to mark done,
  "+ Add task…" and Enter to add (500 characters at most). "Tasks file of another version: shown
  read only" disables changes; "Could not save the task" means the write failed and nothing changed.
- **Notifications:** Plasma's history, newest first, as plain text; the cross dismisses one,
  Clear removes the old ones. No action buttons: notifications never approve (SR-17).
- **Playing Music:** the first MPRIS player on the session bus: artwork, title, artist, progress
  (read once a second while the popup is open), previous, play or pause, next. "Nothing playing"
  without a player.

## How

`org.zeroos.files` (C++ module, `qml/org.zeroos.files/`) for the two files; Plasma's
`org.kde.notificationmanager` model; MPRIS through Plasma's QML D-Bus module. No network
(OS-206), no command (OS-64).

## Test

`TESTS=today dev/smoke.sh` (after `just qml-modules`): QML errors, V-SH17, the plasmoid in the bar
with Meta+W, and the popup opened through "activate widget" with fixture agenda, tasks and a
notification written to the test session's own data folder (screenshot `today-open.png`).
Resizing by pointer and the music card with a real player are manual checks.
