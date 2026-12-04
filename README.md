# zeroos-shell

The ZeroOS desktop shell, built **on KDE Plasma 6.8**, not beside it (OS-38). It gives Plasma the
ZeroOS look, an ambient status bar, a navigation spine, five Spaces, an adaptive layout engine and
the ZeroAI runner of KRunner. Licence: Apache-2.0 (OS-35). Maintainers: [MAINTAINERS.md](MAINTAINERS.md).

The design of every part is in the design repository, `ZeroOS/docs/os/components/` (one document
per component, listed in its `00-index.md`), with the reasons in `ZeroOS/docs/os/13-decisions.md`.

## Status

Aligned with the approved designs, part by part (OS-46), and tested in a headless Plasma 6.8.3
session (`dev/smoke.sh`). Not yet installed in the image: `zeroos-image` takes the shell at the
commit pinned in its `shell.ref` (OS-185) and so far copies only the theme.

| Component | Directory | Design | State |
|---|---|---|---|
| Global theme | `theme/` | `zeroos-theme.md` | Aligned; in the image |
| ZeroAI pill | `plasmoids/org.zeroos.zeroai/` | `zeroos-status-bar.md` | Aligned (PR #2) |
| Resource chips and GPU helper | `plasmoids/org.zeroos.resources/`, `helpers/zeroos-gpu-status/` | `zeroos-status-bar.md` | Aligned (PR #3) |
| Navigation spine | `plasmoids/org.zeroos.spine/` | `zeroos-spine.md` | Aligned (PR #4) |
| Spaces indicator and layout control | `plasmoids/org.zeroos.spaces/`, `plasmoids/org.zeroos.layoutengine/` | `zeroos-status-bar.md`, `zeroos-layouts.md` | Aligned (PR #5); status bar version 2 |
| Theme switcher | `plasmoids/org.zeroos.themeswitch/` | `zeroos-status-bar.md` version 2, `zeroos-theme.md` version 2 | Aligned |
| Dock | `plasmoids/org.zeroos.dock/` | `zeroos-dock.md` version 1 | Aligned; the private Personal input waits |
| Today hub | `plasmoids/org.zeroos.today/`, `qml/org.zeroos.files/` | `zeroos-today.md` version 1, `zeroos-files.md` version 1 | Aligned; the Active Task card waits for P2 |
| Control Center | `plasmoids/org.zeroos.controlcenter/` | `zeroos-control-center.md` version 2 | Aligned; Face Guard waits for its design |
| Workspaces overview | `plasmoids/org.zeroos.overview/` | `zeroos-overview.md` version 1 | Aligned |
| Space desktops | `plasmoids/org.zeroos.spacedesk/` | `zeroos-spacedesk.md` version 3 | Aligned |
| KWin layout script | `kwin/scripts/org.zeroos.layouts/` | `zeroos-layouts.md` | Aligned for presets (PR #5) |
| ZeroAI KRunner runner | `krunner/` | `zeroos-krunner-zeroai.md` | Aligned (PR #6) |
| Spaces | `spaces/` | `zeroos-spaces.md` | Aligned (PR #8): KWin defaults in `/etc/xdg`, no code at login |
| System Settings pages, System Monitor page | — | Not written | After version 1 (OS-69) |

Manual checks still open: clicking the bar and the spine with a pointer (V-SH12, V-SH21), the
ZeroAI match drawn in KRunner's window, idle power with the bar on the laptop (V-SH11), and
presets after a real KWin restart and login (V-SH55).

## Rules

- Every figure shown comes from a system source; no mock values (OS-38).
- No plasmoid runs a command: they talk to D-Bus through Plasma's QML D-Bus module (OS-64, OS-186).
- Nothing here approves anything; consequential actions belong to ZeroAI's approval path (AG-06).
- The desktop works without ZeroAI: every ZeroAI element says it is off or unavailable.

## Repository map

| Path | What it holds |
|---|---|
| `theme/` | Four global themes (Carbon Dusk, Alabaster, Arctic Slate, Obsidian Violet) and `org.zeroos.desktop` with the panel layout: colour schemes, Plasma styles, Aurorae window frames, wallpaper, marks |
| `plasmoids/` | The eleven ZeroOS plasmoids, each with its `README.md` |
| `qml/` | Compiled QML modules (C++), each with its `README.md`: `org.zeroos.files` |
| `kwin/scripts/org.zeroos.layouts/` | The layout engine (patterns, presets, groups) |
| `helpers/zeroos-gpu-status/` | Rust user service for the GPU chip |
| `krunner/` | Rust D-Bus runner for KRunner |
| `spaces/` | KWin defaults: the five Spaces and the starting window rules |
| `install.sh` | Installs everything into a data prefix (development or image) |
| `dev/` | Development box, nested and headless Plasma sessions, session tests |
| `ci/`, `.github/` | File guard, CI workflow, CODEOWNERS |
| `tools/zeroos-gen/` | Rust generators: colours, window frames, wallpaper, Zero's 3D body |
| `docs/user/` | What each part does for the owner and how to use it |
| `docs/dev/` | Setup, build, test, tools, release and rollback |
| `docs/api/` | D-Bus interfaces, configuration files, shortcuts and units |

## Quick start (development)

Inside the `zeroos-dev` box (see [docs/dev/README.md](docs/dev/README.md) for setup from a clean
machine):

```bash
just check                         # every static check, as CI runs them
just build-helpers                 # release builds of the Rust services
TESTS="spine bar-controls" dev/smoke.sh   # headless Plasma session tests; output in build/smoke/
```

Zero's body and overlay live in the ZeroAI repository, not here.
