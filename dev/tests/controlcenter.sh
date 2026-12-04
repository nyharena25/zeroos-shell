# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Control Center (ZeroOS zeroos-control-center.md v2, OS-244): the plasmoid loads without QML
# errors, including Plasma's private audio and brightness modules (V-SH81, load part), has no
# command engine (V-SH17), sits before the tray on the first display, the tray hides its own
# network, audio, battery, Bluetooth, brightness and bell items, and the popup opens.
# The test never presses a tile: Wi-Fi, Bluetooth and power profiles are on the system bus, which
# the box shares with the laptop. Pressing each control (V-SH81), the password on Face Guard
# (V-SH83, needs the presence design) and Emergency Stop with a pointer (V-SH85) stay manual.
# Screenshot: controlcenter-open.png. Run: TESTS=controlcenter dev/smoke.sh
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }
script() {
  dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell \
    org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1 | sed -n 's/^ *string "\(.*\)"$/\1/p'
}
bar='panels().filter(function(p){return p.location=="top"&&p.screen==0})[0]'

if grep -E "org\.zeroos\.controlcenter.*(rror|is not a type|not installed|not creatable)" "$out/plasmashell.log"; then
  fail "Control Center has QML errors in plasmashell.log"
else
  pass "Control Center and its Plasma modules load without QML errors"
fi
if grep -rn -E 'executable|plasma5support|dbus-send|"sh ' "$here/plasmoids/org.zeroos.controlcenter/contents"; then
  fail "V-SH17: command engine or shell in the Control Center"
else
  pass "V-SH17: no command engine or shell in the Control Center"
fi

hidden=$(script "var t=$bar.widgets(\"org.kde.plasma.systemtray\")[0]; t.currentConfigGroup=[\"General\"]; print(t.readConfig(\"hiddenItems\",\"\"))")
missing=""
for item in notifications networkmanagement volume battery bluetooth brightness; do
  [[ "$hidden" == *"org.kde.plasma.$item"* ]] || missing="$missing $item"
done
if [[ -z "$missing" ]]; then pass "tray hides the items the Control Center holds"; else fail "tray still shows:$missing"; fi

id=$(script "var w=$bar.widgets(\"org.zeroos.controlcenter\")[0]; if(w){w.globalShortcut=\"Meta+Ctrl+Alt+F11\"; print(w.id)}")
echo "INFO Control Center applet id: $id"
if [[ -n "$id" ]]; then pass "Control Center sits in the first display's status bar"; else fail "no Control Center in the status bar"; fi
sleep 2
dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/plasmashell \
  org.kde.kglobalaccel.Component.invokeShortcut "string:activate widget $id"
sleep 5
spectacle --background --nonotify --fullscreen --output "$out/controlcenter-open.png" >/dev/null 2>&1 || true
script "$bar.widgets(\"org.zeroos.controlcenter\")[0].globalShortcut=\"\"; print(\"shortcut cleared\")" | sed 's/^/INFO /'
echo "INFO check controlcenter-open.png by eye: header buttons, volume and brightness rows, eight tiles (Face Guard 'Not available'), AI Core, Shield, Access"
