# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Space desktops (ZeroOS zeroos-spacedesk.md v3, OS-232, OS-252, OS-255): the widget sits on the first
# display's desktop, loads without QML errors, has no command engine (V-SH17), and shows Home's
# cards on Space 1, the Research desk on Space 3, the Personal sidebar and widgets on Space 5, the Cloud Connect card on Space 6 and
# nothing on Spaces 2 and 4 (V-SH90, from its own log lines); six desktops exist (V-SH99 part).
# Home version 3: Zero's body (3D when the converted model is installed, V-SH105), a saved widget
# position drawn in place (V-SH103), and the spotlight set through evaluateScript (V-SH104).
# Screenshots: spacedesk-space<N>.png, home-moved.png, home-spotlight.png. Run: TESTS=spacedesk dev/smoke.sh
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }
desk() {
  dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/kwin \
    org.kde.kglobalaccel.Component.invokeShortcut "string:Switch to Desktop $1"
  sleep 3
}
if grep -E "org\.zeroos\.spacedesk.*(rror|is not a type|not installed|not creatable)|error when loading applet .org\.zeroos\.spacedesk" "$out/plasmashell.log"; then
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
declare -A want=([1]=home [2]=none [3]=research [4]=none [5]=personal [6]=cloud)
for d in 2 3 4 5 6 1; do
  desk "$d"
  got=$(grep -a "zeroos-spacedesk: space $d shows" "$out/plasmashell.log" | tail -1 | awk '{print $NF}')
  if [[ "$got" == "${want[$d]}" ]]; then pass "V-SH90: Space $d shows $got"; else fail "V-SH90: Space $d shows '$got', expected ${want[$d]}"; fi
  spectacle --background --nonotify --fullscreen --output "$out/spacedesk-space$d.png" >/dev/null 2>&1 || true
done

# ---- Home version 3 (section 18) ----
script() {
  dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell \
    org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1 | sed -n 's/^ *string "\(.*\)"$/\1/p'
}
w='desktops().filter(function(d){return d.screen==0})[0].widgets("org.zeroos.spacedesk")[0]'
desk 1
sleep 4
body=$(grep -ao "zeroos-spacedesk: Zero's body [a-z0-9]*" "$out/plasmashell.log" | tail -1 | awk '{print $NF}')
if [[ -f "$XDG_DATA_HOME/zeroos/avatar/ZeroAvatar.qml" ]]; then
  if [[ "$body" == 3d ]]; then pass "V-SH105: Zero's 3D body loaded"; else fail "V-SH105: body '$body' with the model installed"; fi
else
  if [[ "$body" == image ]]; then pass "V-SH105: no model installed, Zero's image shown"; else fail "V-SH105: body '$body' without the model"; fi
fi
# V-SH103: a saved position is where the widget is drawn (moved by config, as a drop saves it).
script "var a=$w; a.currentConfigGroup=[\"General\"]; a.writeConfig(\"positions\", JSON.stringify({telemetry:[420,40]})); print(\"ok\")" >/dev/null
sleep 3
spectacle --background --nonotify --fullscreen --output "$out/home-moved.png" >/dev/null 2>&1 || true
saved=$(script "var a=$w; a.currentConfigGroup=[\"General\"]; print(a.readConfig(\"positions\",\"\"))")
if [[ "$saved" == *'"telemetry":[420,40]'* ]]; then pass "V-SH103: position saved in the applet's configuration ($saved)"; else fail "V-SH103: positions '$saved'"; fi
# V-SH104: the spotlight key makes the widget grow and Zero walk to it.
script "var a=$w; a.currentConfigGroup=[\"General\"]; a.writeConfig(\"spotlight\", \"music@$(date +%s)\"); print(\"ok\")" >/dev/null
sleep 2
spectacle --background --nonotify --fullscreen --output "$out/home-spotlight.png" >/dev/null 2>&1 || true
if grep -aq "zeroos-spacedesk: spotlight music" "$out/plasmashell.log"; then pass "V-SH104: spotlight on music"; else fail "V-SH104: no spotlight line"; fi
sleep 5
spectacle --background --nonotify --fullscreen --output "$out/home-walked.png" >/dev/null 2>&1 || true
if grep -aA2 "zeroos-spacedesk: spotlit music card" "$out/plasmashell.log" | grep -q "Zero walks to"; then pass "V-SH104: Zero walks ($(grep -ao 'Zero walks to [-0-9. ]*' "$out/plasmashell.log" | tail -1))"; else fail "V-SH104: Zero did not walk"; fi
echo "INFO check home-moved.png (Telemetry at 420,40), home-spotlight.png (Music grown with a glow), home-walked.png (Zero under Music) by eye"

# ---- Research version 5 (section 20) ----
# V-SH107: the Research desk draws a saved state (written by config, as the desk saves it). Test data
# lives only in this nested session's applet configuration.
desk 3
script "var a=$w; a.currentConfigGroup=[\"General\"]; a.writeConfig(\"research\", JSON.stringify({question:\"Which layout helps readers resume after an interruption?\", next:\"Compare the two CHI papers' figures\", edited:new Date().toISOString(), sources:[{id:\"s1\",title:\"No task left behind (CHI 2005)\",url:\"https://example.org/chi05\",read:true},{id:\"s2\",title:\"When the Tab Comes Due (CHI 2021)\",url:\"https://example.org/chi21\",read:false}], evidence:[{id:\"e1\",quote:\"57% of working spheres are interrupted\",source:\"s1\"}], notes:\"Claim: a resume cue shortens the lag.\"})); print(\"ok\")" >/dev/null
sleep 3
spectacle --background --nonotify --fullscreen --output "$out/research-filled.png" >/dev/null 2>&1 || true
saved=$(script "var a=$w; a.currentConfigGroup=[\"General\"]; print(a.readConfig(\"research\",\"\"))")
if [[ "$saved" == *'"source":"s1"'* ]]; then pass "V-SH107: research desk state saved in the applet's configuration"; else fail "V-SH107: research '$saved'"; fi
echo "INFO check spacedesk-space3.png (empty Research desk) and research-filled.png (question, 2 sources, 1 quote, notes) by eye"
