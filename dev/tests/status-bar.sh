# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Status bar version 2 (ZeroOS zeroos-status-bar.md section 17, OS-224): the three zones in their
# order, the ZeroOS button, the theme switcher, the Hardware Monitor popover and that it writes no
# file (V-SH66, file part), and one notification bell only.
# Screenshots: status-bar.png, hardware-monitor.png. Run: TESTS=status-bar dev/smoke.sh
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }

# Evaluate one Plasma desktop script and print its text output.
# $1: script text.
script() {
  dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell \
    org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1 | sed -n 's/^ *string "\(.*\)"$/\1/p'
}
# The first display's status bar, in the desktop scripting language.
bar='panels().filter(function(p){return p.location=="top"&&p.screen==0})[0]'

for p in org.zeroos.resources org.zeroos.spaces org.zeroos.zeroai org.zeroos.themeswitch; do
  if grep -E "$p.*(rror|is not a type|not installed)" "$out/plasmashell.log"; then
    fail "$p has QML errors in plasmashell.log"
  else
    pass "$p loads without QML errors"
  fi
  if grep -rn -E 'executable|plasma5support|dbus-send|"sh ' "$here/plasmoids/$p/contents"; then
    fail "V-SH17: command engine or shell in $p"
  else
    pass "V-SH17: no command engine or shell in $p"
  fi
done

# Order of the first display's status bar.
order=$(script "var p=$bar; print(p.widgets().map(function(w){var r=\"\"; if(w.type==\"org.zeroos.spaces\"){w.currentConfigGroup=[\"General\"]; r=\":\"+w.readConfig(\"role\",\"spaces\")} return w.type+r}).join(\" \"))")
echo "INFO top bar: $order"
expected="org.zeroos.spaces:brand org.zeroos.zeroai org.zeroos.spaces:spaces org.zeroos.overview org.zeroos.layoutengine org.kde.plasma.panelspacer org.zeroos.today org.kde.plasma.panelspacer org.zeroos.resources org.zeroos.themeswitch org.zeroos.controlcenter org.kde.plasma.systemtray"
if [[ "$order" == "$expected" ]]; then pass "three zones in the designed order"; else fail "bar order differs: expected $expected"; fi

# One bell: the tray hides its own notifications item.
hidden=$(script "var t=$bar.widgets(\"org.kde.plasma.systemtray\")[0]; t.currentConfigGroup=[\"General\"]; print(t.readConfig(\"hiddenItems\",\"\"))")
if [[ "$hidden" == *org.kde.plasma.notifications* ]]; then pass "tray hides its notifications item ($hidden)"; else fail "tray hiddenItems: '$hidden'"; fi

spectacle --background --nonotify --fullscreen --output "$out/status-bar.png" >/dev/null 2>&1 || true

# Open the Hardware Monitor through the applet's activation shortcut, set for the test only.
id=$(script "var w=$bar.widgets(\"org.zeroos.resources\")[0]; w.globalShortcut=\"Meta+Ctrl+Alt+F12\"; print(w.id)")
echo "INFO resources applet id: $id"
sleep 2
marker=$(mktemp)
dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/plasmashell \
  org.kde.kglobalaccel.Component.invokeShortcut "string:activate widget $id" 2>&1 | head -2
sleep 8
spectacle --background --nonotify --fullscreen --output "$out/hardware-monitor.png" >/dev/null 2>&1 || true
# Files the session wrote while the popover was open, minus Plasma's own bookkeeping.
written=$(find "${XDG_CONFIG_HOME:-$HOME/.config}" "${XDG_DATA_HOME:-$HOME/.local/share}" -type f -newer "$marker" 2>/dev/null \
          | grep -v -E 'plasma-org.kde.plasma.desktop-appletsrc|kglobalshortcutsrc|plasmashellrc|kactivitymanagerd|plasmanotifyrc|spectaclerc|/Pictures/|recently-used.xbel' || true)
rm -f "$marker"
if [[ -z "$written" ]]; then pass "V-SH66: no file written while the Hardware Monitor is open"; else fail "V-SH66: files written: $written"; fi
script "$bar.widgets(\"org.zeroos.resources\")[0].globalShortcut=\"\"; print(\"shortcut cleared\")" | sed 's/^/INFO /'
echo "INFO check status-bar.png and hardware-monitor.png by eye"
