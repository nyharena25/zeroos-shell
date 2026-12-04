# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# ZeroOS dock (ZeroOS zeroos-dock.md version 1, OS-228): the plasmoid loads without QML errors and
# has no command engine (V-SH17); each Space shows its pinned applications and only its own
# windows (V-SH74, V-SH73 window part), read from the dock's own log lines; the input turns on
# while a process owns org.zeroos.zeroai.Session1. Typing into the input and clicking icons need a
# pointer and a keyboard (V-SH75 typing part, V-SH21-style manual check).
# Screenshots: dock-space<N>.png, dock-session.png. Run: TESTS=dock dev/smoke.sh
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }
shot() { spectacle --background --nonotify --fullscreen --output "$out/$1.png" >/dev/null 2>&1 || true; }
desk() {
  dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/kwin \
    org.kde.kglobalaccel.Component.invokeShortcut "string:Switch to Desktop $1"
  sleep 3
}
# The dock's last log line for Space $1.
last_line() { grep -a "zeroos-dock: space $1 " "$out/plasmashell.log" | tail -1 | sed 's/.*zeroos-dock: //'; }

if grep -E "org\.zeroos\.dock.*(rror|is not a type|not installed)|error when loading applet .org\.zeroos\.dock" "$out/plasmashell.log"; then
  fail "dock has QML errors in plasmashell.log"
else
  pass "dock loads without QML errors"
fi
if grep -rn -E 'executable|plasma5support|dbus-send|"sh ' "$here/plasmoids/org.zeroos.dock/contents"; then
  fail "V-SH17: command engine or shell in the dock"
else
  pass "V-SH17: no command engine or shell in the dock"
fi

# Pinned slots of the owner's design (section 6, OS-254) with the applications installed in the
# zeroos-dev box (Dolphin and Konsole only): every slot shows, an application that is not installed
# as "missing:<first word of its label>", and Home's Home button as "home". Konsole runs on
# Development during the test, so there it moves from the pinned group to the windows group.
declare -A want=(
  [1]="home,org.kde.dolphin,missing:Browser"
  [2]="missing:VS,missing:Browser"
  [3]="missing:Browser,org.kde.konsole,missing:ONLYOFFICE"
  [4]="missing:Browser,missing:Artcraft"
  [5]=""
  [6]=""
)
konsole >/dev/null 2>&1 &   # the window rule puts it on Development
sleep 4
for d in 1 2 3 4 5 6; do
  desk "$d"
  line=$(last_line "$d")
  echo "INFO Space $d: $line"
  pinned=$(sed -n 's/.* pinned \([^ ]*\) windows.*/\1/p' <<<"$line")
  if [[ "$pinned" == "${want[$d]}" ]]; then pass "V-SH74: Space $d pinned '$pinned'"; else fail "V-SH74: Space $d pinned '$pinned', expected '${want[$d]}'"; fi
  shot "dock-space$d"
done
w2=$(last_line 2 | sed -n 's/.* windows \([0-9]*\)$/\1/p')
w1=$(last_line 1 | sed -n 's/.* windows \([0-9]*\)$/\1/p')
if [[ "${w2:-0}" -ge 1 && "${w1:-1}" == 0 ]]; then
  pass "V-SH73: Konsole's window shows on Development ($w2) and not on Home ($w1)"
else
  fail "V-SH73: windows on Development '$w2', on Home '$w1'"
fi

# The input turns on while a process owns the session's bus name.
desk 1
dbus-test-tool echo --session --name=org.zeroos.zeroai.Session1 >/dev/null 2>&1 &
stub=$!
sleep 3
shot dock-session
kill "$stub" 2>/dev/null
pkill -x konsole 2>/dev/null
echo "INFO check dock-space1.png by eye: Today, Home (marked), Dolphin, dimmed Browser, 'Ask ZeroAI…' even with ZeroAI not running"
