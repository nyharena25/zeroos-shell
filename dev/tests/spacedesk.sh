# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Space desktops (ZeroOS zeroos-spacedesk.md v2, OS-232, OS-252): the widget sits on the first
# display's desktop, loads without QML errors, has no command engine (V-SH17), and shows Home's
# cards on Space 1, the Personal icons and cards on Space 5, the Cloud Connect card on Space 6 and
# nothing on Spaces 2 to 4 (V-SH90, from its own log lines); six desktops exist (V-SH99 part).
# Screenshots: spacedesk-space<N>.png. Run: TESTS=spacedesk dev/smoke.sh
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }
desk() {
  dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/kwin \
    org.kde.kglobalaccel.Component.invokeShortcut "string:Switch to Desktop $1"
  sleep 3
}
if grep -E "org\.zeroos\.spacedesk.*(rror|is not a type|not installed|not creatable)" "$out/plasmashell.log"; then
  fail "spacedesk has QML errors in plasmashell.log"
else
  pass "spacedesk loads without QML errors"
fi
if grep -rn -E 'executable|plasma5support|dbus-send|"sh ' "$here/plasmoids/org.zeroos.spacedesk/contents"; then
  fail "V-SH17: command engine or shell in spacedesk"
else
  pass "V-SH17: no command engine or shell in spacedesk"
fi
n=$(dbus-send --session --print-reply --dest=org.kde.KWin /VirtualDesktopManager org.freedesktop.DBus.Properties.Get \
    string:org.kde.KWin.VirtualDesktopManager string:count 2>&1 | grep -o 'uint32 [0-9]*' | awk '{print $2}')
if [[ "$n" == 6 ]]; then pass "V-SH99: six Spaces"; else fail "V-SH99: $n Spaces"; fi
declare -A want=([1]=home [2]=none [3]=none [4]=none [5]=personal [6]=cloud)
for d in 2 3 4 5 6 1; do
  desk "$d"
  got=$(grep -a "zeroos-spacedesk: space $d shows" "$out/plasmashell.log" | tail -1 | awk '{print $NF}')
  if [[ "$got" == "${want[$d]}" ]]; then pass "V-SH90: Space $d shows $got"; else fail "V-SH90: Space $d shows '$got', expected ${want[$d]}"; fi
  spectacle --background --nonotify --fullscreen --output "$out/spacedesk-space$d.png" >/dev/null 2>&1 || true
done
