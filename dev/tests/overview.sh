# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Workspaces overview (ZeroOS zeroos-overview.md v1, OS-231): the plasmoid loads without QML errors,
# has no command engine (V-SH17), sits in the first display's bar with Meta+O, opens through
# Plasma's "activate widget" route (the one Meta+O, the spine and the Space name use) as a layer
# over the whole display (V-SH87), shows Konsole's window on the Development card (V-SH88, live
# thumbnail or drawn rectangle), and closes on a second activation. Clicking a card and Escape need
# a pointer and a keyboard (V-SH89 click part). Screenshots: overview-open.png, overview-closed.png.
# Run: TESTS=overview dev/smoke.sh
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }
shot() { spectacle --background --nonotify --fullscreen --output "$out/$1.png" >/dev/null 2>&1 || true; }
script() {
  dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell \
    org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1 | sed -n 's/^ *string "\(.*\)"$/\1/p'
}
bar='panels().filter(function(p){return p.location=="top"&&p.screen==0})[0]'

if grep -E "org\.zeroos\.overview.*(rror|is not a type|not installed|not creatable)" "$out/plasmashell.log"; then
  fail "overview has QML errors in plasmashell.log"
else
  pass "overview loads without QML errors"
fi
if grep -rn -E 'executable|plasma5support|dbus-send|"sh ' "$here/plasmoids/org.zeroos.overview/contents"; then
  fail "V-SH17: command engine or shell in the overview"
else
  pass "V-SH17: no command engine or shell in the overview"
fi

id=$(script "var w=$bar.widgets(\"org.zeroos.overview\")[0]; print(w?w.id:\"\")")
shortcut=$(script "var w=$bar.widgets(\"org.zeroos.overview\")[0]; print(w?w.globalShortcut:\"\")")
if [[ -n "$id" && "$shortcut" == "Meta+O" ]]; then pass "overview sits in the bar with Meta+O"; else fail "overview id '$id', shortcut '$shortcut'"; fi

konsole >/dev/null 2>&1 &   # its window rule puts it on Development
sleep 5
# Toggles the overview through the route Meta+O uses.
activate() {
  dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/plasmashell \
    org.kde.kglobalaccel.Component.invokeShortcut "string:activate widget $id"
}
activate
sleep 5
shot overview-open
activate
sleep 3
shot overview-closed
pkill -x konsole 2>/dev/null
echo "INFO compare overview-open.png (layer over the display, five cards, Konsole on Development, Personal blurred) and overview-closed.png (desktop) by eye"
