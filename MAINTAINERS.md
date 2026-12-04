# Maintainers

Every component of `zeroos-shell`, its paths, its maintainer, its design document in the design
repository (`ZeroOS/docs/os/components/`) and its decision rows (`ZeroOS/docs/os/13-decisions.md`).
The owner maintains every component; an agent is named only as the last writer (AGENTS.md 11.3).
`.github/CODEOWNERS` points every path to the owner.

| Component | Paths | Maintainer | Last writer | Design document | Decision rows |
|---|---|---|---|---|---|
| Global theme (look-and-feel, colours, Plasma style, wallpaper, mark, panel layout) | `theme/`, `tools/make-colors.py`, `tools/make-aurorae.py`, `tools/make-wallpaper.py` | The owner | Claude Code | `zeroos-theme.md` (version 2) | OS-38, OS-42, OS-67, OS-72, OS-211, OS-213, OS-222, OS-223 |
| Status bar: ZeroAI pill | `plasmoids/org.zeroos.zeroai/` | The owner | Claude Code | `zeroos-status-bar.md` (version 2) | OS-64, OS-65, OS-73, OS-186, OS-224 |
| Status bar: resource chips | `plasmoids/org.zeroos.resources/` | The owner | Claude Code | `zeroos-status-bar.md` (version 2) | OS-38, OS-40, OS-64, OS-73, OS-224 |
| Status bar: GPU helper | `helpers/zeroos-gpu-status/` | The owner | Claude Code | `zeroos-status-bar.md` | OS-40, OS-64, OS-73, OS-187 |
| Status bar: Spaces indicator | `plasmoids/org.zeroos.spaces/` | The owner | Claude Code | `zeroos-status-bar.md` (version 2) | OS-39, OS-64, OS-73, OS-224 |
| Status bar: layout control | `plasmoids/org.zeroos.layoutengine/` | The owner | Claude Code | `zeroos-status-bar.md`, `zeroos-layouts.md` | OS-64, OS-73, OS-126, OS-224 |
| Status bar: theme switcher | `plasmoids/org.zeroos.themeswitch/` | The owner | Claude Code | `zeroos-status-bar.md` (version 2) | OS-64, OS-199, OS-211, OS-224 |
| Dock | `plasmoids/org.zeroos.dock/` | The owner | Claude Code | `zeroos-dock.md` (version 1) | OS-42, OS-64, OS-202, OS-203, OS-204, OS-228 |
| Today hub | `plasmoids/org.zeroos.today/` | The owner | Claude Code | `zeroos-today.md` (version 1) | OS-199, OS-205, OS-206, OS-229, OS-235 |
| Control Center | `plasmoids/org.zeroos.controlcenter/` | The owner | Claude Code | `zeroos-control-center.md` (version 2) | OS-207 to OS-210, OS-239 to OS-244 |
| Workspaces overview | `plasmoids/org.zeroos.overview/` | The owner | Claude Code | `zeroos-overview.md` (version 1) | OS-199, OS-212, OS-231 |
| Space desktops | `plasmoids/org.zeroos.spacedesk/` | The owner | Claude Code | `zeroos-spacedesk.md` (version 3) | OS-217 to OS-220, OS-232, OS-252, OS-255 |
| Shell file access (C++ QML module) | `qml/org.zeroos.files/` | The owner | Claude Code | `zeroos-files.md` (version 2) | OS-235 to OS-239, OS-243 |
| Navigation spine | `plasmoids/org.zeroos.spine/` | The owner | Claude Code | `zeroos-spine.md` (version 3) | OS-38, OS-42, OS-64, OS-74, OS-188, OS-200, OS-201, OS-225 |
| KWin layout script | `kwin/scripts/org.zeroos.layouts/` | The owner | Claude Code | `zeroos-layouts.md` (version 1) | OS-38, OS-70, OS-126 |
| Spaces | `spaces/` | The owner | Claude Code | `zeroos-spaces.md` (version 1) | OS-39, OS-66, OS-75 |
| ZeroAI KRunner runner | `krunner/` | The owner | Claude Code | `zeroos-krunner-zeroai.md` (version 1) | OS-68, OS-76, AG-35, AG-132 |
| Installer, checks, CI, test session | `install.sh`, `justfile`, `ci/`, `.github/workflows/`, `dev/` | The owner | Claude Code | `ZeroOS/docs/development-environment.md` | OS-41, OS-98, OS-99, OS-102, OS-108 |
| Documentation | `README.md`, `docs/`, `CHANGELOG.md`, this file | The owner | Claude Code | AGENTS.md section 11 | — |
