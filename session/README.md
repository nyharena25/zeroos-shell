# session: first-run creation of the Spaces (scaffold, not aligned)

**This folder is the frozen scaffold (OS-46) and does not match its design yet.** The design,
`ZeroOS/docs/os/components/zeroos-spaces.md` (OS-39, OS-66, OS-75), ships the five Spaces as KWin
configuration defaults in `/etc/xdg/kwinrc` and `kwinrulesrc` (target folder `spaces/`), with no
code at login. Until that is done, this script is what creates them.
Maintainer: the owner ([MAINTAINERS.md](../MAINTAINERS.md)).

## What it does today

`zeroos-shell-firstrun` runs once from autostart (`org.zeroos.shell-firstrun.desktop`, Plasma
only). On a session that still has KWin's single default desktop, it names desktop 1 **Home** and
creates **Development, Research, Creative, Personal** through KWin's `VirtualDesktopManager`
over D-Bus, then writes `[FirstRun] spaces=true` in `~/.config/zeroos-shellrc` so it never runs
again and never undoes the owner's later changes to the desktops.

To run it again on purpose: delete that key or file, remove the extra desktops, log out and in.

## Test

`TESTS=phase3 dev/smoke.sh` checks the five names and that a second run changes nothing.
