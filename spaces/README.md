# spaces: the five Spaces as KWin defaults

Five named virtual desktops and the starting window rules, shipped as KWin configuration defaults
with no code at login. Design: `ZeroOS/docs/os/components/zeroos-spaces.md` (OS-39, OS-66,
OS-75; V-SH40, V-SH41). Status: aligned; replaces the scaffold's first-run script.
Maintainer: the owner ([MAINTAINERS.md](../MAINTAINERS.md)).

## Files

| File | Installed as | Holds |
|---|---|---|
| `kwinrc` | `/etc/xdg/kwinrc` | `[Desktops]`: `Number=5`, `Rows=1`, `Name_1=Home` … `Name_5=Personal`, each with a fixed `Id_N` (`5a3f6b10-0000-4000-8000-00000000000N`) |
| `kwinrulesrc` | `/etc/xdg/kwinrulesrc` | Starting rules, "apply initially" only (`desktopsrule=3`): Konsole (`org.kde.konsole`), Kate (`org.kde.kate`) and VS Code (`code`) open on Development; ONLYOFFICE (class containing `onlyoffice`) on Creative |

`install.sh` installs them only when `XDG_DEFAULTS_DIR` is set: the image sets `/etc/xdg`,
`dev/smoke.sh` a folder it puts on `XDG_CONFIG_DIRS`.

## Behaviour

- A fresh account starts with the five Spaces. KWin reads the defaults and writes nothing to the
  account's `~/.config/kwinrc` until the owner changes a desktop.
- Once the owner renames, adds or removes a desktop, KWin keeps the owner's choice in
  `~/.config/kwinrc`, which wins over these defaults from then on; image updates change only the
  defaults (OS-66).
- A rule decides only where a window first opens; the owner can move it anywhere afterwards.
- To go back to the defaults: delete the `[Desktops]` group from `~/.config/kwinrc` and log in again.

## Rules

Never change the `Id_N` values: the rules name Spaces by id. Adding a rule: a new group in
`kwinrulesrc`, its name added to `rules=` and `count=` raised; use `wmclassmatch=1` with the exact
application id when it is known (on Wayland, Konsole is `org.kde.konsole`, not `konsole`).

## Test

`TESTS=phase3 dev/smoke.sh` checks the five names, that nothing is written to the account's
`kwinrc`, and that Konsole and Kate open on Development. Still manual: a rename surviving a new
login and a fresh account in the image VM (V-SH40), the VS Code and ONLYOFFICE classes on the
laptop (V-SH41).
