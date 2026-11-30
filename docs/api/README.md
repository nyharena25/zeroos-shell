# The ZeroOS shell: interfaces

Every interface the shell offers or relies on. Who may call: any client of the owner's session
bus; everything here is read-only or opens a window, so its risk level is R0. Nothing needs polkit.

## D-Bus services offered

### `org.zeroos.GpuStatus1` (helper `zeroos-gpu-status`)

Object `/org/zeroos/GpuStatus`, interface `org.zeroos.GpuStatus1`, introspection in
[org.zeroos.GpuStatus1.xml](org.zeroos.GpuStatus1.xml). Read-only properties, each announced with
`org.freedesktop.DBus.Properties.PropertiesChanged` when it changes:

| Property | Type | Meaning |
|---|---|---|
| `State` | s | `none` (no NVIDIA display device), `asleep` (not `active` in sysfs; not woken), `unavailable` (awake, NVML gave no reading), `active` |
| `UtilizationPercent` | u | 0–100; 0 unless `active` |
| `VramUsedMiB`, `VramTotalMiB` | u | MiB; 0 unless `active` |

Timing: sysfs every 3 s; NVML at most once per 15 s while awake (OS-187), so values can be up to
15 s old. Errors: the service has no methods; a missing service means "helper not running".
Started by D-Bus activation; no options; exits 1 on a bus error, including its session bus going away (it pings the bus daemon every 3 s).

### `org.zeroos.ZeroAIRunner` (runner `zeroos-krunner-zeroai`)

Object `/runner`, KRunner's interface `org.kde.krunner1` (KF6), introspection in
[org.kde.krunner1-runner.xml](org.kde.krunner1-runner.xml):

| Method | Signature | Before P2 |
|---|---|---|
| `Match` | `s → a(sssida{sv})` | For a query whose first word is `zero` (any case) followed by more words: one match `("zeroai-unavailable", "ZeroAI unavailable", "zeroai-logo", 50, 1.0, {"subtext": "Zero's core arrives in phase P2", "actions": []})`; otherwise an empty list |
| `Actions` | `→ a(sss)` | Empty |
| `Run` | `ss →` | Does nothing |
| `Teardown` | `→` | Does nothing |
| `SetActivationToken` | `s →` | Does nothing |

KRunner may send several `Match` calls before one returns; they are served in order. Started by
D-Bus activation; exits after 5 minutes without a call.

## D-Bus services used

| Service, object, member | Used by | Purpose |
|---|---|---|
| `org.kde.kglobalaccel`, `/component/kwin`, `org.kde.kglobalaccel.Component.invokeShortcut(s)` | Spaces, layout control, spine | KWin's and the layout script's shortcuts (names below) |
| `org.kde.kglobalaccel`, `/component/org_kde_plasma_systemmonitor_desktop`, `invokeShortcut("processes" \| "overview")` | Spine | System Monitor pages (V-SH22) |
| `org.freedesktop.FileManager1`, `/org/freedesktop/FileManager1`, `ShowFolders(as, s)` | Spine | Dolphin in the home folder |
| `org.kde.krunner`, `/App`, `org.kde.krunner.App.display()` | ZeroAI pill | Open KRunner |
| Name owner of `org.zeroos.zeroai.Session1` | ZeroAI pill | Zero's session present or not (AG-133) |
| Name owner of `org.kde.KWin` | Layout control | Re-send the preset after KWin returns |

## Shortcut names

| Component | Name | Default key |
|---|---|---|
| KWin | `Switch to Desktop 1` … `Switch to Desktop 5`, `Switch to Next Desktop`, `Switch to Previous Desktop`, `Overview` | Plasma's |
| `org.zeroos.layouts` | `ZeroOS Split` | Meta+Alt+S |
| | `ZeroOS Grid` | Meta+Alt+G |
| | `ZeroOS Overlap` | Meta+Alt+O |
| | `ZeroOS Toggle Group` | Meta+Alt+C |
| | `ZeroOS Preset Traditional`, `ZeroOS Preset Organized`, `ZeroOS Preset Connected` | None |

Names are fixed English; callers never translate them.

## Configuration files

| Path | Format | Keys | Default | Invalid value |
|---|---|---|---|---|
| `~/.config/zeroos-layoutsrc` | INI (Qt `Settings`), group `[Presets]` | One key per Space id (KWin desktop UUID), value `traditional`, `organized` or `connected` | Missing key: `traditional` | Read as `traditional` |
| `/etc/xdg/kwinrc` | KConfig, group `[Desktops]` | `Number=5`, `Rows=1`, `Id_N` (fixed UUIDs), `Name_N` | Five Spaces | KWin falls back to its own defaults; the owner's `~/.config/kwinrc` wins (`spaces/README.md`) |
| `/etc/xdg/kwinrulesrc` | KWin window rules | `[General] count`, `rules`; per rule `wmclass`, `wmclassmatch`, `desktops` (desktop id), `desktopsrule=3` | Four starting rules | A rule that matches no window does nothing |
| `share/krunner/dbusplugins/org.zeroos.zeroai-runner.desktop` | KRunner plugin | `X-Plasma-API=DBus`, `X-Plasma-DBusRunner-Service=org.zeroos.ZeroAIRunner`, `X-Plasma-DBusRunner-Path=/runner`, `X-Plasma-Request-Actions-Once=true`, `X-KDE-PluginInfo-EnabledByDefault=true` | — | KRunner skips the runner |

## Files read

`/sys/bus/pci/devices/*/vendor`, `class`, `power/runtime_status` (GPU helper, read-only); NVML
through `libnvidia-ml.so.1`, only while the device is `active`.

## systemd user units (image only)

| Unit | Started by | Sandbox | Restart |
|---|---|---|---|
| `zeroos-gpu-status.service` (`Type=dbus`, `BusName=org.zeroos.GpuStatus1`) | D-Bus activation | `PrivateNetwork=yes`, `RestrictAddressFamilies=AF_UNIX`, `NoNewPrivileges=yes`, `ProtectHome=tmpfs` + `BindPaths=%t/bus`, `ProtectSystem=strict`, `MemoryMax=32M` (V-SH16) | `on-failure`; `PartOf=graphical-session.target` |
| `zeroos-krunner-zeroai.service` (`Type=dbus`, `BusName=org.zeroos.ZeroAIRunner`) | D-Bus activation | Same (V-SH53) | `on-failure`; exits by itself when idle |

Both run as the owner. `ProtectHome=yes` is not used because it also hides `/run/user` and the
session bus socket (corrections 86 and 88).
