# org.zeroos.controlcenter: the Control Center

In the status bar: the network state and the battery, just before the tray on the first display.
A click opens quick settings. Design: `ZeroOS/docs/os/components/zeroos-control-center.md`,
version 2 (OS-207 to OS-210, OS-239 to OS-244). Status: aligned; Face Guard waits for the presence
design. Maintainer: the owner ([MAINTAINERS.md](../../MAINTAINERS.md)).

## Behaviour

| Part | What it does | Route |
|---|---|---|
| Header | Battery and draw; Screenshot, Settings, Lock, Power | UPower; Spectacle's `_launch` shortcut; KCMLauncher; `org.freedesktop.ScreenSaver.Lock`; `org.kde.LogoutPrompt.promptAll` |
| Volume | Default output, 0 to 100 % | Plasma's audio module (`PreferredDevice.sink`) |
| Brightness | First display | Plasma's brightness module (PowerDevil); "No brightness control" without a backlight |
| Wi-Fi, airplane | Radio on and off; airplane keeps the radios' previous states and restores them | NetworkManager `WirelessEnabled`, BluezQt `bluetoothBlocked` |
| Bluetooth | On and off | BluezQt `Manager.bluetoothBlocked` |
| Tailnet | Shows whether `tailscale0` is up; a tap explains it is switched outside the shell | NetworkManager (OS-242) |
| Power mode | Cycles Quiet, Balanced, Performance | `net.hadess.PowerProfiles.ActiveProfile` |
| Face Guard | "Not available" until the presence design exists; turning it off will ask the password (OS-208) | — |
| Night light | Pauses and resumes | Plasma's `NightLightInhibitor` |
| Do Not Disturb | Holds notifications back until turned off | Plasma's notification settings |
| AI Core | Core status; Open ZeroAI; Emergency Stop asks once, then opens Zero's overlay where its own stop is; never a password | `org.zeroos.zeroai.Status1.CoreStatus`; `Intent1.Ask("")` (OS-241, SR-33) |
| Shield | Overall status, SELinux, firewall zone, failed services, staged update; "unknown" when the report lacks a figure | `org.zeroos.files` `Health` (`/run/zeroos/health.json`, OS-239) |
| Access | Opens the Fonts, Colours and Workspace pages of System Settings | KCMLauncher (OS-240) |

The tray keeps other applications' icons and hides its own network, audio, battery, Bluetooth,
brightness and bell items. Volume and brightness use private Plasma modules; V-SH81 checks after
each Plasma update that they still load. No command runs (OS-64).

## Test

`TESTS=controlcenter dev/smoke.sh`: QML errors (including the private modules), V-SH17, the tray's
hidden items, the plasmoid in the bar, and a screenshot of the open popup. The test presses no
tile: the system bus is shared with the laptop, and in the box UPower, NetworkManager and power
profiles are not reachable, so the battery, Wi-Fi and power tiles are checked on the laptop.
