# The ZeroOS shell: developer guide

Setup, build, run, debug, test, release and rollback, and every tool and CI job of
`zeroos-shell`. The rules for agents are in `AGENTS.md`; the designs are in
`ZeroOS/docs/os/components/`.

## Setup from a clean machine

Host: any Linux with Podman and Distrobox (the owner's laptop runs Ubuntu with GNOME). Everything
else runs in the `zeroos-dev` box: Fedora 45 toolbox image with Plasma 6.8.3, KWin, KRunner,
System Monitor, Dolphin, Qt 6 and KDE Frameworks development packages, ShellCheck, gitleaks, jq.

```bash
git clone https://github.com/nyharena25/zeroos-shell.git
git clone https://github.com/nyharena25/ZeroOS.git          # designs, beside this repository
cd zeroos-shell
dev/create-box.sh                                            # creates 'zeroos-dev' once
distrobox enter zeroos-dev -- ../ZeroOS/tools/dev/install-rustup.sh   # Rust and cargo-deny, once
```

Rust: the toolchain is pinned per crate in `rust-toolchain.toml` (1.100.1, as ZeroAI) and lives in
`~/.cargo/bin`; the `justfile` puts that folder on the `PATH` itself. `cargo-deny` 0.22.2 comes
from the same install script.

## Build and install

| Command | Does |
|---|---|
| `just build-helpers` | Release builds of `helpers/zeroos-gpu-status` and `krunner/` |
| `./install.sh` | Installs into `~/.local/share` and `~/.local/bin` (development) |
| `BIN_DIR=/usr/bin SYSTEMD_USER_DIR=/usr/lib/systemd/user XDG_DEFAULTS_DIR=/etc/xdg ./install.sh /usr/share` | Installs as the image does, with the user units, the D-Bus activation files and the Spaces defaults |

`install.sh` copies every plasmoid, the KWin script and the theme, installs the Rust binaries
when built, and writes the D-Bus activation files. Without `SYSTEMD_USER_DIR` it skips the
sandboxed units (they hide home folders, so they cannot start a binary from one) and drops the
runner's `SystemdService` line so a plain session bus can start it.

## Run

| Command | Session |
|---|---|
| `dev/smoke.sh` | Headless Plasma on KWin's virtual backend; screenshot `build/smoke/desktop.png` |
| `TESTS="name …" dev/smoke.sh` | Same, then runs `dev/tests/<name>.sh` inside; logs in `build/smoke/<name>.log` |
| `OUTPUTS=2 dev/smoke.sh` | Two virtual displays |
| `ACTIONS=1 dev/smoke.sh` | Exercises KWin shortcuts and the pill with screenshots |
| `dev/nested-plasma.sh` | An interactive nested Plasma window on the host: installs the working tree, applies the ZeroOS look and panels on the first run (`RESET=1` again), own Desktop folder |

The sessions use their own config, data, state and cache folders under `~/.cache/zeroos-nested/`, never
the host's. Variables: `WIDTH`, `HEIGHT` (default 1600×900), `SETTLE` (seconds to wait, default 10),
`ZEROOS_NESTED_HOME`.

## Debug

- QML: `build/smoke/plasmashell.log` (the scripts set `QT_FORCE_STDERR_LOGGING=1`; without it Qt
  sends QML messages to the journal). Plasmoids log failed D-Bus calls with `console.warn`.
- KWin script: `zeroos-layouts:` lines in `build/smoke/kwin.log`.
- D-Bus: `dbus-send --session --print-reply …` or `busctl --user` against the services in
  `docs/api/README.md`.
- Rust services: run the release binary by hand on the host's session bus, as in their READMEs.

## Tests

| Test | Command | Checks |
|---|---|---|
| Static checks | `just check` | Package metadata, qmllint, ShellCheck, Rust services (fmt, clippy `-D warnings`, tests, doc gate, licences), `git diff --check`, file guard, gitleaks |
| Rust unit tests | `just helpers` | 12 tests in the GPU helper, 3 in the runner |
| `zeroai-pill` | `TESTS=zeroai-pill dev/smoke.sh` | Pill loads; screenshots with and without `org.zeroos.zeroai.Session1` |
| `gpu-chip` | `TESTS=gpu-chip dev/smoke.sh` | Resources plasmoid loads; helper publishes `State`; screenshots |
| `spine` | `TESTS=spine dev/smoke.sh` | V-SH17, V-SH22, five entries with the System Monitor and Library routes (V-SH67), hiding on Spaces 4 and 5 (V-SH68) |
| `bar-controls` | `TESTS=bar-controls dev/smoke.sh` | Spaces and layout plasmoids load; V-SH17; Space switch; V-SH55 read side |
| `spacedesk` | `TESTS=spacedesk dev/smoke.sh` | Spacedesk loads, V-SH17, six Spaces, what each Space shows (V-SH90), Home version 3: Zero's body (V-SH105), saved position (V-SH103), spotlight (V-SH104); screenshots. Zero's 3D body needs `qt6-qtquick3d-devel` (balsam) in the box and the owner's `zeroai.vrm` |
| `overview` | `TESTS=overview dev/smoke.sh` | Overview loads, V-SH17, Meta+O in the bar, opens over the display and closes through "activate widget" with Konsole on Development; screenshots |
| `controlcenter` | `TESTS=controlcenter dev/smoke.sh` | Control Center and its Plasma modules load, V-SH17, tray hidden items, plasmoid in the bar, popup screenshot; presses no tile |
| `today` | `TESTS=today dev/smoke.sh` (after `just qml-modules`) | Today and `org.zeroos.files` load, V-SH17, Today in the bar with Meta+W, popup opened through "activate widget" with fixture agenda, tasks and a notification; screenshots |
| `qml-modules` | `just qml-modules` | CMake build of `qml/*` with warnings as errors, then their QtTest unit tests (V-SH93, V-SH94) |
| `qml-doc` | `just qml-doc` | Doxygen gate of `qml/*`: every public item documented, warnings fail |
| `dock` | `TESTS=dock dev/smoke.sh` | Dock loads, V-SH17, each Space's slots with missing applications dimmed and Home's Home button (V-SH74, OS-254), windows only of the current Space (V-SH73 window part); screenshots |
| `status-bar` | `TESTS=status-bar dev/smoke.sh` | Status bar version 2: four plasmoids load, V-SH17, three zones in order, one bell, Hardware Monitor opens and writes no file (V-SH66 file part); screenshots |
| `theme` | `TESTS=theme dev/smoke.sh` | Panel thicknesses (V-SH62), Aurorae frames per theme (V-SH61), a screenshot of each theme |
| `desktop-probes` | `TESTS=desktop-probes dev/smoke.sh` | Plasma feasibility probes V-SH60, V-SH68, V-SH73, V-SH88, V-SH90 |
| `krunner-zeroai` | `TESTS=krunner-zeroai dev/smoke.sh` | KRunner loads the plugin; V-SH51; V-SH52 |
| `layouts` | `TESTS=layouts dev/smoke.sh` | Layouts version 2: Master-Stack 6 px gaps and per-Space ratio on Development and Research, again after reloading the script (V-SH72); Focus (V-SH57) |
| `phase3` | `TESTS=phase3 dev/smoke.sh` | Spaces from the defaults (V-SH40), starting rules (V-SH41), Split, Grid, groups, Organized, Space switch |
| `multimonitor` | `OUTPUTS=2 TESTS=multimonitor dev/smoke.sh` | Patterns stay on the active display |
| `kwin-probe` | `TESTS=kwin-probe dev/smoke.sh` | Prints KWin scripting facts used by the design |

Rust-service tests need `just build-helpers` first. CI runs the static checks only; paste the
session test output in the pull request (OS-108). Manual checks with a pointer or on the laptop
are listed in each component README and in the design's verification table.

QML and JavaScript have no doc-comment linter yet: every property, signal and function carries a
JSDoc-style comment, checked in review (AGENTS.md 11.2).

## Tools

| Tool | Purpose | Arguments, exit codes |
|---|---|---|
| `install.sh` | Install into a data prefix | `[DATA_DIR]`; env `BIN_DIR`, `SYSTEMD_USER_DIR`, `XDG_DEFAULTS_DIR`; exits non-zero on the first failure |
| `dev/create-box.sh` | Create the `zeroos-dev` box | None; 0 when the box exists or was created |
| `dev/smoke.sh` | Headless session and tests | `[OUT_DIR]` (default `build/smoke`); env above; re-enters the box when run on the host |
| `dev/nested-plasma.sh` | Interactive nested session with the ZeroOS shell | env `WIDTH`, `HEIGHT`, `RESET=1` (re-apply the look and panels), `SETTLE`, `ZEROOS_NESTED_HOME` |
| `ci/check-files.sh` | Refuse forbidden files since a base commit (OS-98) | `BASE`; 0 pass, 1 forbidden file, 2 usage or git error; `.forbidden-allow` lists exceptions |
| `ci/check-languages.sh` | Language rule V-45 (OS-55): fails when any Python file is tracked | none; 0 pass, 1 Python found |
| `zeroos-gen colors` (`tools/zeroos-gen/target/release/zeroos-gen`, built by `just build-helpers`) | Generate the four colour schemes and Plasma style colours from the palettes in `tools/zeroos-gen/src/palette.rs`, then check contrast (V-SH63) | `REPO_ROOT` writes and checks; `--check` only checks; exit 1 when a text pair is below 4.5:1 |
| `zeroos-gen aurorae` | Generate the four Aurorae window decorations from the same palettes | `REPO_ROOT`; exit 0 |
| `zeroos-gen wallpaper` | Generate the wallpaper PNG (pixels identical to the committed one) | `OUT.png [WIDTH HEIGHT]` |
| `zeroos-gen avatar` | Convert Zero's `zeroai.vrm` into the poseable `ZeroAvatar.qml` with Qt's balsam (install.sh runs it) | `MODEL.vrm OUT_DIR [BALSAM]` |
| `just <target>` | `check`, `metadata`, `qml`, `shellcheck`, `languages`, `helpers`, `build-helpers`, `diff-check`, `files`, `secrets`, `smoke` | `BASE` env sets the comparison commit (default `origin/main`) |

CI (`.github/workflows/checks.yml`): job **Shell checks** in the Fedora toolbox container (metadata,
qmllint, ShellCheck, diff check, file guard, gitleaks) and job **Rust helpers** on the Ubuntu runner
(`just helpers` with pinned `just` and `cargo-deny`, checksums verified). Both run on every pull
request and on pushes to `main` and `agent/**`.

## Workflows

- **Change a component:** design first in the ZeroOS repository if behaviour changes (AGENTS.md
  11.1); then code, tests, the component README, `docs/` and `CHANGELOG.md` in the same pull
  request (11.8). Branch `agent/<agent>/<area>`; add files by name; Conventional Commits.
- **Release:** merge to `main`; then, in `zeroos-image`, a pull request that moves `shell.ref` to
  the new commit and copies the newly aligned parts. The image CI builds, signs, tests and promotes
  it; the laptop gets it with its next update.
- **Rollback:** on the laptop, `sudo bootc rollback` returns to the previous image; in the
  repositories, revert the `shell.ref` change in `zeroos-image`.
- **Recovery:** a broken panel layout is reset with
  `plasma-apply-lookandfeel --apply org.zeroos.desktop --resetLayout`; a stuck Rust service is
  restarted by D-Bus activation on the next call, or `systemctl --user restart <unit>`.
