# org.zeroos.spacedesk: the Space desktops

One widget on the first display's desktop that shows each Space's own content. Design:
`ZeroOS/docs/os/components/zeroos-spacedesk.md`, version 2 (OS-217 to OS-220, OS-232, OS-246,
OS-248, OS-252). Status: aligned. Maintainer: the owner ([MAINTAINERS.md](../../MAINTAINERS.md)).

| Space | Shows |
|---|---|
| 1 Home | **ZeroOS** card (Ask ZeroAI, three open tasks, Space buttons) and **System Telemetry** card (CPU, RAM, GPU, temperature with 60 s lines; health figures or "unknown"), styled like ZeroOS windows |
| 2–4 | Nothing: the windows fill those Spaces |
| 5 Personal | Icon column (Element, MemryNote, YT Music, Dolphin, Browser when installed; Tasks opens the Today hub; History disabled) and Agenda (week strip, next-up countdown), Tasks (tick, add) and Notifications (+Task, Clear) cards |
| 6 Cloud | While KRDC is not on Cloud: the **Connect** card with the instance state (from Zero's `CloudInstance` status, "unknown" until the core provides it) and a Connect button that starts KRDC; no start or stop (OS-248) |

The right side stays free for the avatar. Sensors run only while Home is shown; nothing about
the owner's activity is recorded (OS-220). Tasks, agenda and health come from `org.zeroos.files`;
applications start through Plasma's task model. The layout places it at 72, 56 on the first
display, up to 900 px wide. The Space is read when the change arrives, not from a binding.

Test: `TESTS=spacedesk dev/smoke.sh` (V-SH17, six Spaces, what each Space shows, screenshots).
