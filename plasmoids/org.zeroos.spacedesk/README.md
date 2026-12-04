# org.zeroos.spacedesk: the Space desktops

One widget on the first display's desktop that shows each Space's own content. Design:
`ZeroOS/docs/os/components/zeroos-spacedesk.md`, version 3 (OS-217 to OS-220, OS-232, OS-246,
OS-248, OS-252, OS-255). Status: aligned. Maintainer: the owner ([MAINTAINERS.md](../../MAINTAINERS.md)).

| Space | Shows |
|---|---|
| 1 Home | A living desktop (section 18): Zero's 3D stage (`ZeroStage.qml`) under glass widgets (`GlassCard.qml`) dragged by their header, positions saved; widgets ZeroOS, System Telemetry, Notifications, Music (MPRIS), Events, Shortcuts, Notes, and Weather, News, AI usage, Cloud billing as interface only; control strip with Roam, Center, Mini and the widget list; spotlight through the `spotlight` key |
| 2–4 | Nothing: the windows fill those Spaces |
| 5 Personal | Icon column (Element, MemryNote, YT Music, Dolphin, Browser when installed; Tasks opens the Today hub; History disabled) and Agenda (week strip, next-up countdown), Tasks (tick, add) and Notifications (+Task, Clear) cards |
| 6 Cloud | While KRDC is not on Cloud: the **Connect** card with the instance state (from Zero's `CloudInstance` status, "unknown" until the core provides it) and a Connect button that starts KRDC; no start or stop (OS-248) |

Sensors and the 3D view run only while Home is shown; nothing about the owner's activity is
recorded (OS-220). Tasks, agenda and health come from `org.zeroos.files`; applications start
through Plasma's task model. The layout gives it the whole area between the status bar, the spine
and the dock of the first display. The Space is read when the change arrives, not from a binding.

## Zero's body and the spotlight

`install.sh` converts the owner's rigged model (`zeroai.vrm`, 13 MB, not in this repository;
`ZEROOS_AVATAR_VRM` names it) with `zeroos-gen avatar` (tools/zeroos-gen) and Qt's `balsam`
(`qt6-qtquick3d-devel`) into `~/.local/share/zeroos/avatar/ZeroAvatar.qml`, which has a pose
property per driven joint (`pose_L_UpperArm`, ... in degrees). `ZeroStage.qml` lowers the arms,
breathes, walks (legs, arms, hips, bob), turns to face where she goes and follows the pointer with
her head. Without the converted model it shows `images/zero-fullbody.png` walking the same way.

Spotlight: set the applet's `spotlight` key to `<widget>@<token>` (any changing token), for
example through `org.kde.PlasmaShell.evaluateScript` with
`desktops()[0].widgets("org.zeroos.spacedesk")[0]` and `writeConfig("spotlight", "weather@1")`.
The widget grows with a glow for 6 s and Zero walks to the floor under it. Settings
(`contents/config/main.xml`): `widgets`, `positions` (JSON), `notes`, `spotlight`, `roam`, `mini`.

Test: `TESTS=spacedesk dev/smoke.sh` (V-SH17, six Spaces, what each Space shows, Zero's body V-SH105, saved position V-SH103, spotlight V-SH104, screenshots).
