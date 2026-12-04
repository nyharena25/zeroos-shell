# The ZeroOS shell: user guide

What the shell adds to Plasma, how to use each part, how to undo it, and what each message means.
Plasma's own features (applications, notifications, System Settings, KRunner's own results) work
as usual and are not repeated here.

## Concepts and glossary

| Term | Meaning |
|---|---|
| Status bar | The floating bar at the top of every display, in three zones: left, the ZeroOS button, ZeroAI pill, Spaces and layout preset; centre, the clock and notification bell; right, the resource chips and theme switcher (tray on the first display only) |
| Spine | The vertical icon rail on the left of the first display: Home, Spaces, Library, System Monitor, Settings; hidden on the Creative and Personal Spaces |
| Space | One of six named virtual desktops: Home, Development, Research, Creative, Personal, Cloud; Meta+1 to Meta+5 and Meta+7 (Meta+6 is ZeroAI) |
| Pattern | A one-time arrangement of the current Space: Split, Grid, Overlap, Master-Stack, Focus |
| Preset | What happens to new windows on a Space: Traditional, Organized, Connected; one per Space |
| Group | Windows of a Space that raise and minimise together |
| ZeroAI | The agent layer of ZeroOS (repository `ZeroAI`). Until phase P2 its core is not installed; the shell says so rather than pretending |

What the shell deliberately does not do: it shows no invented figure, runs no command from the
bar or the spine, approves nothing, never wakes the dGPU to read it, and keeps working without
ZeroAI.

## Status bar

### ZeroAI pill

- **"ZeroAI"** with a grey dot, tooltip "ZeroAI off": Zero's session is not running. Nothing is
  broken; the desktop works without it.
- **"ZeroAI"** with a green dot, tooltip "Core unavailable": Zero's session runs, its core arrives
  in phase P2. A red dot for a stopped core comes with the core's status in P2.
- Click the pill for details; **Open intent surface** opens KRunner.

### Resource chips

| Chip | Shows |
|---|---|
| CPU | Use in percent, with a ring; updated at most every 2 s |
| RAM | Memory used in GiB, with a ring for the percentage |
| GPU | A green dot and **asleep** while the NVIDIA GPU is powered down (it is never woken just to be read); while it is awake, "4060" with its use in percent and a cyan ring; **—** when no reading exists (see the tooltip) |
| Temp | Hottest CPU core in °C, with a small thermometer that turns from cyan to amber as it warms; **—** when the sensor gives nothing |

Click the chips to open the **Hardware Monitor**: four charts (CPU, RAM, GPU, temperature) of the
last 60 seconds. The history lives in memory only and starts empty each time the desktop starts;
the GPU chart has a gap while the GPU sleeps. Press Escape or click elsewhere to close it.

GPU tooltip messages: "GPU asleep (not woken to read it)"; "GPU awake, no reading available" (the
driver gave no figures, the next reading comes within 15 s); "No NVIDIA GPU"; "GPU …" (the GPU
helper is not running; it restarts by itself).

Utilisation and VRAM are read at most every 15 s while the GPU is awake, so the GPU can still power
down when idle; the figures may be up to 15 s old (OS-187).

### Spaces indicator

Click a dot to go to that Space; scroll over the dots for the next or previous Space; hover a dot
for its name. The current Space shows as a bar, followed by its number and name ("1 / Home"); click
the name, press Meta+O or use the spine's Spaces entry for the **Workspaces overview**: one card
per Space with a preview of its windows (Personal's is blurred), its preset, and its key; click a
card to go there, Escape to close.

### ZeroOS button, clock and theme switcher

- **ZeroOS** (left end): goes to Home. Apps start from the dock, KRunner (Alt+Space) or the
  overview; the bar has no application menu.
- **Clock and bell** (centre): click, press Meta+W or use the dock's Today button to open the
  **Today hub**: today's agenda, your tasks, your notifications and the music playing. An accent
  dot on the bell means unread notifications.
- **Theme switcher** (right): the current theme's swatch and name. Click it or press Meta+T to open
  System Settings on the Global Theme page and pick another; Plasma does not let the bar switch
  themes by itself (V-SH60).

### Layout control

Click the preset chip (grid icon and the current preset's name):

- **Layout presets** for the current Space. Traditional: nothing happens to new windows.
  Organized: the Space is kept in a grid as windows open and close (choosing it arranges the
  Space once at once). Connected: new windows join the Space's group. The choice is saved for that
  Space and comes back after a restart or a new login.
- **Arrange now**: Split (two front windows side by side), Grid, Overlap (cascade), Master-Stack
  (the front window large on the left, the others stacked on the right) and Focus (the active
  window centred). Only the active display is arranged, with 6 px between windows. Master-Stack's
  main window takes 68 % of the width on Development, 58 % on Research and 65 % elsewhere; the
  layout engine's README says how to change these. No Space arranges windows on its own:
  Development opens windows like any desktop, and the 68/32 split happens only when you run
  Master-Stack.
- **Connect or disconnect the active window** from the Space's group.

Keyboard: Meta+Alt+S split, Meta+Alt+G grid, Meta+Alt+O overlap, Meta+Alt+M master-stack,
Meta+Alt+F focus, Meta+Alt+C connect.
KWin's own snapping and tiling (drag to an edge, Meta+T) stay available. To undo an arrangement,
move or resize windows as usual; to undo a preset, choose Traditional. Groups are forgotten at
logout.

## Today hub

| Card | Shows | Where it comes from |
|---|---|---|
| Agenda | Today's events; the next one in bold | `~/.local/share/zeroos/agenda.ics`: export your calendar (or MemryNote) to this file |
| Tasks | Your tasks; tick, or type and press Enter to add | `~/.local/share/zeroos/tasks.json`, shared with the Personal Space |
| Notifications | Recent notifications; × dismisses one, Clear removes the old ones | Plasma |
| Playing Music | The playing track with previous, play/pause, next | Any music player (MPRIS) |

S, M and L set the width; you can also drag the popup's edge. Messages: "No calendar" (export
your calendar to the file above), "Calendar file could not be read" (the file is over 2 MB or not
a calendar), "Tasks file of another version: shown read only", "Could not save the task" (disk
full or permissions; nothing was changed). Weather, news and Zero's current task are not there
yet.

## Home, Personal and Cloud desktops

**Home** shows the ZeroOS card (ask Zero, your open tasks, buttons to the other Spaces) and the
System Telemetry card. **Personal** shows your apps in a column, your agenda for the week,
your tasks and your notifications ("+Task" turns one into a task). **Cloud** (Meta+7) is your
cloud Ubuntu desktop: press **Connect** to open it full screen in KRDC over the tailnet;
clipboard and file sharing stay off unless you turn them on for that session. Starting or
stopping the cloud machine goes through Zero, with your approval. The spine and the dock are
hidden on Creative, Personal and Cloud.

## Control Center

Click the network and battery icons at the right of the status bar. Inside: battery and power
draw; Screenshot, Settings, Lock and Power; volume and brightness; tiles for Wi-Fi, Bluetooth,
tailnet (shows only whether Tailscale is connected), power mode (Quiet, Balanced, Performance),
Face Guard (not available yet), night light, Do Not Disturb and airplane mode. At the bottom:
**AI Core** (Zero's status; Emergency Stop asks once and opens Zero's window, where you stop it),
**Shield** (health figures; "unknown" when the system has not reported them) and **Access**
(opens the System Settings pages for text size, colours and animations).

## Dock

The row at the bottom of the first display shows what belongs to the Space you are on:

| Space | Pinned applications |
|---|---|
| Home | Dolphin, Firefox |
| Development | VS Code, Konsole, Firefox |
| Research | Firefox, Konsole, ONLYOFFICE |
| Creative | Firefox (Artcraft later) |
| Personal | none: only "Ask ZeroAI privately…" |

After them come the Space's open windows; the active one has a wider accent mark. Click a pinned
application to start it, a window to raise it, the active window to minimise it. Applications
that are not installed do not appear.

**Ask ZeroAI…**: type a question and press Enter. The ZeroAI overlay opens with your text filled
in; nothing is sent until you press Enter there. Escape clears the box. "ZeroAI off": Zero is not
running. "Could not open ZeroAI": Zero did not answer within 2 seconds; your text is kept, try
again. The **Today** button opens the Today hub. The private input on Personal is not available
yet.

## Spine

| Entry | Opens |
|---|---|
| Home | The Home Space (highlighted while you are on it) |
| Spaces | The Workspaces overview (Meta+O) |
| Library | Dolphin in your home folder |
| System Monitor | System Monitor on its Overview page; its Processes page is one click away inside |
| Settings | System Settings |

The arrow at the top, or Meta+S, expands the spine into a list with titles and subtitles. On the
Creative and Personal Spaces the spine hides; touch the left edge with the pointer to bring it back
while you are there. If an entry opens
nothing, the application is missing from the system; Plasma shows its own error.

## Spaces

Five Spaces exist from the first login: Home, Development, Research, Creative, Personal. Rename,
add or remove them in System Settings → Window Management → Virtual Desktops; ZeroOS never changes
them back, and image updates do not touch your choice.

Some applications start on a fitting Space: Konsole, Kate and VS Code on Development, ONLYOFFICE on
Creative. Only where a window first opens is decided; move it anywhere afterwards. Change or
remove these rules in System Settings → Window Management → Window Rules.

## KRunner and ZeroAI

Open KRunner (Alt+Space or the pill's button) and type as usual. A query that starts with `zero`
followed by more words (`zero summarise my notes`) also shows **ZeroAI unavailable** —
"Zero's core arrives in phase P2". Choosing it does nothing. The query is not kept or sent
anywhere. To hide the result entirely: System Settings → Search → Plasma Search → disable "ZeroAI".

## Look

The ZeroOS global theme is applied to new accounts: Carbon Dusk, graphite with violet and cyan
accents. Three more ZeroOS themes are installed: **Alabaster** (light), **Arctic Slate** (slate
blue) and **Obsidian Violet**. To switch: System Settings → Colors & Themes → Global Theme, then
pick one. Switching changes colours, panel style and window frames, never your panels. Undo: pick
the previous theme the same way. The theme switcher in the status bar and Meta+T open this same
page, because Plasma offers no way to switch themes without running a program (V-SH60).

Window frames: a 34 px titlebar with the application's icon on the left and minimise, maximise
and close on the right, rounded corners.

To get the ZeroOS panels back after changing them, apply the "ZeroOS" global theme with "Use
desktop layout from theme" checked (this replaces your panel changes).
