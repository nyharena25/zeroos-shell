# Changelog

User-visible changes of `zeroos-shell`, newest first. The image installs the shell at the commit
pinned in `zeroos-image/shell.ref`; a version here becomes visible on the laptop when that pin
moves (docs/dev/README.md, "Release").

## Unreleased

### Added

- `tools/zeroos-gen` (Rust) replaces the four Python generators (colours, Aurorae frames,
  wallpaper, Zero's avatar), with the same output; `just languages` fails on any Python file
  (V-45, OS-55).
- Home version 3 (`zeroos-spacedesk.md` section 18, OS-255): a living desktop with Zero's own
  3D body (from `zeroai.vrm`, converted at install by `zeroos-gen avatar` with Qt's
  balsam) on a 3D floor, walking where you click, roaming, Center and Mini; glass widgets you
  drag (ZeroOS, Telemetry, Notifications, Music, Events, Shortcuts, Notes, Weather, News, AI
  usage, Cloud billing); a spotlight that grows a widget and sends Zero to it.
- Review fixes (OS-254): the dock shows every designed slot (missing apps dimmed) and Home's Home
  button; "Ask ZeroAI…" even before Zero runs; the Today button sits in the dock panel so the
  hub opens above it, with the Active Task, Weather and News cards as interface; notifications
  pop up at the bottom centre; `RESET=1` restores the six Space names.
- Layouts version 2 (`zeroos-layouts.md` section 17, OS-227, OS-142): 6 px gap; two new
  patterns, Master-Stack (Meta+Alt+M) and Focus (Meta+Alt+F), also in the layout chip's popup;
  Master-Stack's ratio per Space, 68/32 on Development, 58/42 on Research, 65/35 elsewhere, set in
  the script's configuration in kwinrc.
- Theme version 2 (`zeroos-theme.md` section 17, OS-223): four global themes, Carbon Dusk (the
  default), Alabaster, Arctic Slate and Obsidian Violet, each with its colour scheme, Plasma style
  and Aurorae window frames (34 px titlebar, rounded corners, application icon, − □ ×). Every text
  colour pair reaches WCAG AA (V-SH63). `org.zeroos.desktop`, `ZeroOS.colors` and the `ZeroOS`
  Plasma style remain as Carbon Dusk, so existing settings and the image keep working.
- Status bar version 2 (`zeroos-status-bar.md` section 17, OS-224): three zones (ZeroOS button,
  ZeroAI pill, Spaces "1 / Home" and preset chip; clock and bell centred; resource chips and the
  new theme switcher), a temperature chip, the RAM chip in GiB, the Hardware Monitor popover with
  60 s charts kept in memory, and thin separators between groups. The Plasma launcher is replaced
  by the ZeroOS button. The pill always reads "ZeroAI" with a grey or green dot.
- A sixth Space, **Cloud** (Meta+7; OS-245, OS-249): KRDC full screen with a Connect card; the
  spine and dock hide there; Meta+1 to Meta+5 and Meta+7 switch Spaces (new
  `spaces/kglobalshortcutsrc`). Window rules: Kate's removed (OS-222), ONLYOFFICE free (OS-215),
  KRDC to Cloud and Element to Personal.
- Space desktops `org.zeroos.spacedesk` (`zeroos-spacedesk.md` v2): Home cards, Personal icons
  and cards, Cloud Connect card.
- Workspaces overview `org.zeroos.overview` (`zeroos-overview.md`, OS-231): five Space cards with
  window previews, Personal blurred; Meta+O, the spine's Spaces entry and the Space name open it.
- Control Center `org.zeroos.controlcenter` (`zeroos-control-center.md` v2, OS-244): quick settings,
  AI Core (Emergency Stop opens Zero's overlay), Shield from the health report, Access shortcuts.
- `org.zeroos.files` 1.1: a read-only `Health` part for `/run/zeroos/health.json` (OS-243).
- Today hub `org.zeroos.today` (`zeroos-today.md`, OS-229) in place of Plasma's clock and bell:
  agenda from `~/.local/share/zeroos/agenda.ics`, tasks in `~/.local/share/zeroos/tasks.json`,
  notifications and the playing music; Meta+W and the dock's Today button open it.
- `org.zeroos.files` (`zeroos-files.md`, OS-237), a C++ QML module that reads the agenda file
  (KCalendarCore) and writes the tasks file atomically, with unit tests and a Doxygen gate
  (`just qml-modules`, `just qml-doc`). The `zeroos-dev` box needs `kf6-kcalendarcore-devel`.
- `org.zeroos.dock` (`zeroos-dock.md`, OS-228) replaces Plasma's task manager: the current Space's
  pinned applications and windows, and the Ask ZeroAI input, which opens the overlay with the text
  filled in. The Today button and the private input on Personal wait for their parts.
- Spine version 3 (`zeroos-spine.md` section 17, OS-225): five entries (Activity and System become
  one System Monitor entry), Meta+S expands it, and it hides on the Creative and Personal Spaces.
- `org.zeroos.themeswitch`: shows the current theme and opens the Global Theme page (click or
  Meta+T).
- Nested-session tests `status-bar`, `theme` (V-SH61, V-SH62) and `desktop-probes` (V-SH60, V-SH68, V-SH73,
  V-SH88, V-SH90).

### Changed

- Panel thicknesses: status bar 36 px, spine 46 px, dock 48 px.
- Kate is no longer in the dock's launchers: it is not part of ZeroOS (OS-222).

### Fixed

- `dev/nested-plasma.sh` and `dev/smoke.sh` isolate `XDG_STATE_HOME` under `~/.cache/zeroos-nested/`
  so KWin does not read the host's `~/.local/state/kwinstaterc` and open on the wrong Space.
- `zeroos-gpu-status` and `zeroos-krunner-zeroai` exit when their session bus goes away (within 3 s
  and 30 s), instead of running on after the session ends.

Alignment of the frozen scaffold (OS-46) with the approved designs, pull requests #2 to #7.

### Added

- `zeroos-gpu-status`, a sandboxed Rust user service that publishes the dGPU state on D-Bus as
  `org.zeroos.GpuStatus1`, without ever waking the dGPU (OS-40, OS-73). It calls NVML at most once
  every 15 s while the dGPU is awake, so the dGPU can still suspend (OS-187).
- `zeroos-krunner-zeroai`, the ZeroAI runner of KRunner: a query starting with `zero` and more
  words shows "ZeroAI unavailable" until phase P2; nothing happens when it is chosen (OS-76).
- Layout presets are saved per Space in `~/.config/zeroos-layoutsrc` and come back after a
  restart or a new login (OS-126).
- Nested-session tests: `zeroai-pill`, `gpu-chip`, `spine`, `bar-controls`, `krunner-zeroai`.
- Documentation: component READMEs, `docs/user/`, `docs/dev/`, `docs/api/`, this changelog,
  `MAINTAINERS.md`, `CODEOWNERS`.

### Changed

- The owner's logos replace the placeholder mark (OS-189): the ZeroOS "Z" in the launcher and
  the spine; the ZeroAI "ZA" (new icon `zeroai-logo`) for the KRunner runner and the pill.
- No plasmoid runs a command any more (OS-64): the pill, the GPU chip, the Spaces indicator, the
  layout control and the spine talk to D-Bus through Plasma's QML D-Bus module (OS-186).
- The ZeroAI pill watches `org.zeroos.zeroai.Session1`, the name Zero's session owns: grey
  "ZeroAI off" when it is absent, "ZeroAI" with "Core unavailable" when it is present (OS-65).
- The GPU chip shows "—" while its helper is not running.
- The spine opens System Monitor's Processes and Overview pages, Dolphin in the home folder and
  System Settings through public Plasma routes; no helper service is involved (OS-188).
- Choosing a preset no longer re-arranges the Space, except Organized chosen in the bar, which
  arranges it once as before.
- Preset shortcut names are fixed English; translated names would not have reached the script.

### Removed

- The first-run script `session/zeroos-shell-firstrun` and its autostart entry: the five Spaces
  and the starting window rules are KWin defaults in `/etc/xdg` (`spaces/`, OS-66). Konsole, Kate
  and VS Code now open on Development, ONLYOFFICE on Creative.
- `plasmoids/org.zeroos.resources/contents/code/gpu-status.sh` and every use of Plasma's
  `executable` engine.
