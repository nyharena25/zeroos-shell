# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Navigation spine (zeroos-spine.md, version 2, OS-188): the plasmoid loads without QML errors,
# has no command engine or shell (V-SH17), the System Monitor component offers its two actions
# (V-SH22), and the D-Bus routes the spine calls open what they name. Clicking each entry with a
# pointer (V-SH21) and KCMLauncher stay manual. Screenshots: spine-processes.png, spine-folders.png.
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }
shot() { spectacle --background --nonotify --fullscreen --output "$out/$1.png" >/dev/null 2>&1 || true; }
component=/component/org_kde_plasma_systemmonitor_desktop
# Stops the newest process whose command line matches (launched apps keep running otherwise).
stop() { local pid; pid=$(pgrep -n -f "$1") && kill "$pid"; }

if grep -E "org\.zeroos\.spine.*(rror|is not a type|not installed)" "$out/plasmashell.log"; then
  fail "spine has QML errors in plasmashell.log"
else
  pass "spine loads without QML errors"
fi

if grep -rn -E 'executable|plasma5support|dbus-send|"sh ' "$here/plasmoids/org.zeroos.spine"; then
  fail "V-SH17: command engine or shell in the spine package"
else
  pass "V-SH17: no command engine or shell in the spine package"
fi

names=$(dbus-send --session --print-reply --dest=org.kde.kglobalaccel "$component" \
        org.kde.kglobalaccel.Component.shortcutNames 2>&1)
if grep -q '"processes"' <<<"$names" && grep -q '"overview"' <<<"$names"; then
  pass "V-SH22: System Monitor component offers processes and overview"
else
  fail "V-SH22: System Monitor component or its actions missing"
fi

dbus-send --session --type=method_call --dest=org.kde.kglobalaccel "$component" \
  org.kde.kglobalaccel.Component.invokeShortcut string:processes
sleep 5
if pgrep -f "plasma-systemmonitor --page-id processes.page" >/dev/null; then
  pass "Activity route opens System Monitor on Processes"
else
  fail "Activity route did not start System Monitor on Processes"
fi
shot spine-processes
stop "plasma-systemmonitor --page-id processes.page"

reply=$(dbus-send --session --print-reply --reply-timeout=15000 --dest=org.freedesktop.FileManager1 \
  /org/freedesktop/FileManager1 org.freedesktop.FileManager1.ShowFolders "array:string:file://$HOME" string: 2>&1)
echo "INFO ShowFolders reply: $(head -c 200 <<<"$reply" | tr '\n' ' ')"
for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -f "dolphin --new-window" >/dev/null && break; sleep 1; done
echo "INFO dolphin: $(pgrep -a -x dolphin | tr '\n' ';')"
if pgrep -f "dolphin --new-window" >/dev/null; then
  pass "Library route opens a Dolphin window"
else
  fail "Library route did not open a Dolphin window"
fi
shot spine-folders
stop "dolphin --new-window"
stop "dolphin --daemon"
