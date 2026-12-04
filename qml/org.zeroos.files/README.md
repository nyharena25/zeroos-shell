# org.zeroos.files: the shell's agenda and tasks files

A small C++ QML module that gives the Today hub and spacedesk the two files a plain QML plasmoid
cannot reach: it reads `~/.local/share/zeroos/agenda.ics` and reads and writes
`~/.local/share/zeroos/tasks.json` atomically. Design: `ZeroOS/docs/os/components/zeroos-files.md`,
version 2 (OS-235 to OS-239, OS-243). Status: aligned. Maintainer: the owner
([MAINTAINERS.md](../../MAINTAINERS.md)).

## Why it exists

Qt 6 refuses XMLHttpRequest on local files by default and offers QML no way to write a file
(measured in the `zeroos-dev` box on 2026-12-04). Setting Qt's override variables for
`plasmashell` would lift that protection for every plasmoid, so a module with two fixed paths
does the work instead (OS-236).

## What it does

- `Agenda.eventsOn(date)`: today's occurrences from the agenda, with repeat rules and time zones
  applied by KCalendarCore. Times without a zone in the file stay wall-clock times; times with a
  zone or in UTC are shown in the local zone. All-day events are matched by date, because
  KCalendarCore's own lookups leave them out when the local zone and their floating dates
  differ. Refuses files over 2 MB; returns at most 200 occurrences.
- `Tasks`: the task list; `write(list)` replaces the whole file through Qt's `QSaveFile` (a
  temporary file in the same folder, renamed on success), mode 0600, folder 0700. Limits: 500
  tasks, 500 characters per text, 1 MB. A file of another version, or not JSON, is shown read
  only and never written.
- `Health`: `/run/zeroos/health.json`, the report zeroos-health writes, read only and passed to
  QML unchanged as `report`, with `age` in seconds; files over 256 KiB or not a JSON object are
  refused. Its unit test (V-SH98) builds its own copy with the path in the build folder.
- All three watch their file and folder and signal changes. No path comes from QML; no process, no
  network (OS-64). The API and the formats are in [docs/api/README.md](../../docs/api/README.md).

## Build, test, document

Inside the `zeroos-dev` box (needs `kf6-kcalendarcore-devel`, OS-238):

```bash
just qml-modules   # CMake build in build/qml/org.zeroos.files/, warnings as errors, then ctest
just qml-doc       # Doxygen with every warning as an error
```

The unit tests run in Qt's test mode, which points the data folder at `~/.qttest/share`, so they
never touch the owner's files: `tst_agenda` (V-SH93: single, all-day, weekly, yearly all-day and
time-zoned events, missing, oversized and malformed files) and `tst_tasks` (V-SH94: first write,
round trip, modes, no temporary file left, another version, limits, malformed file).

## Install

`install.sh` copies the built module to `QML_INSTALL_DIR`/`org/zeroos/files/` when that variable is
set; `dev/smoke.sh` and `dev/nested-plasma.sh` set it to a folder they put on `QML_IMPORT_PATH`. The
image builds it with `-DZEROOS_QML_DIR` set to its system QML folder (follow-up in `zeroos-image`).
