# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Navigation spine (zeroos-spine.md, version 3, OS-188, OS-200, OS-201, OS-225): the plasmoid loads
# without QML errors, has no command engine or shell (V-SH17), the System Monitor component offers
# its actions (V-SH22), the D-Bus routes of the five entries open what they name (V-SH67, without
# a pointer), and the spine's panel hides on Creative and Personal and shows on the other Spaces
# (V-SH68). Clicking each entry with a pointer (V-SH21) and KCMLauncher stay manual.
# Screenshots: spine-monitor.png, spine-folders.png, spine-hidden.png.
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

if grep -rn -E 'executable|plasma5support|dbus-send|"sh ' "$here/plasmoids/org.zeroos.spine/contents"; then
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

entries=$(grep -c -E '^ *\{ key: "' "$here/plasmoids/org.zeroos.spine/contents/ui/main.qml")
if [[ "$entries" == 5 ]]; then pass "V-SH67: five entries in the package"; else fail "V-SH67: $entries entries"; fi

dbus-send --session --type=method_call --dest=org.kde.kglobalaccel "$component" \
  org.kde.kglobalaccel.Component.invokeShortcut string:overview
sleep 5
echo "INFO system monitor: $(pgrep -a -f '^/usr/s?bin/plasma-systemmonitor' | tr '\n' ';')"
if pgrep -f "plasma-systemmonitor.*overview" >/dev/null; then
  pass "V-SH67: System Monitor route opens System Monitor on Overview"
else
  fail "V-SH67: System Monitor route did not start System Monitor on Overview"
fi
shot spine-monitor
stop "^/usr/s?bin/plasma-systemmonitor"

reply=$(dbus-send --session --print-reply --reply-timeout=15000 --dest=org.freedesktop.FileManager1 \
  /org/freedesktop/FileManager1 org.freedesktop.FileManager1.ShowFolders "array:string:file://$HOME" string: 2>&1)
echo "INFO ShowFolders reply: $(head -c 200 <<<"$reply" | tr '\n' ' ')"
for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -f "dolphin --new-window" >/dev/null && break; sleep 1; done
echo "INFO dolphin: $(pgrep -a -x dolphin | tr '\n' ';')"
if pgrep -f "dolphin --new-window" >/dev/null; then
  pass "V-SH67: Library route opens a Dolphin window"
else
  fail "V-SH67: Library route did not open a Dolphin window"
fi
shot spine-folders
stop "dolphin --new-window"
stop "dolphin --daemon"

# V-SH68: the spine's panel hides on Creative and Personal, shows on Home, Development, Research.
hiding() {
  dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \
    'string:panels().forEach(function(p){if(p.widgets("org.zeroos.spine").length){print(p.hiding)}})' 2>&1 \
    | sed -n 's/^ *string "\(.*\)"$/\1/p'
}
desk() {
  dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/kwin \
    org.kde.kglobalaccel.Component.invokeShortcut "string:Switch to Desktop $1"
  sleep 3
}
for d in 1 2 3 4 5 6 1; do
  desk "$d"
  h=$(hiding)
  want=none; [[ $d == 4 || $d == 5 || $d == 6 ]] && want=autohide
  if [[ "$h" == "$want" ]]; then pass "V-SH68: Space $d spine panel hiding=$h"; else fail "V-SH68: Space $d spine panel hiding='$h', expected $want"; fi
  if [[ $d == 4 ]]; then shot spine-hidden; fi
done
