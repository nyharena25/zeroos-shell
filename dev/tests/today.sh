# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Today hub (ZeroOS zeroos-today.md v1, zeroos-files.md v1; OS-229, OS-235 to OS-237): the plasmoid
# and the org.zeroos.files module load without QML errors, the plasmoid has no command engine
# (V-SH17), the popup opens through Plasma's "activate widget" route (the one Meta+W and the
# dock's Today button use), and it shows fixture agenda events, fixture tasks and a notification
# (V-SH77 notification part). The fixtures go to this session's own data folder ($XDG_DATA_HOME),
# never the owner's. Resizing by pointer (V-SH79) and the music card with a real player stay
# manual. Screenshots: today-bar.png, today-open.png. Run: TESTS=today dev/smoke.sh
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }
shot() { spectacle --background --nonotify --fullscreen --output "$out/$1.png" >/dev/null 2>&1 || true; }
script() {
  dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell \
    org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1 | sed -n 's/^ *string "\(.*\)"$/\1/p'
}

if grep -E "org\.zeroos\.(today|files).*(rror|is not a type|not installed)|module \"org.zeroos.files\"" "$out/plasmashell.log"; then
  fail "Today or org.zeroos.files has QML errors in plasmashell.log"
else
  pass "Today and org.zeroos.files load without QML errors"
fi
if grep -rn -E 'executable|plasma5support|dbus-send|"sh ' "$here/plasmoids/org.zeroos.today/contents"; then
  fail "V-SH17: command engine or shell in the Today plasmoid"
else
  pass "V-SH17: no command engine or shell in the Today plasmoid"
fi

# Fixtures in this session's data folder.
data="${XDG_DATA_HOME:?}/zeroos"
mkdir -p "$data"
day=$(date +%Y%m%d)
next=$(date -d tomorrow +%Y%m%d)
printf 'BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//ZeroOS//test//EN\r\nBEGIN:VEVENT\r\nUID:t1\r\nDTSTAMP:%sT000000Z\r\nDTSTART:%sT230000\r\nDTEND:%sT233000\r\nSUMMARY:Late review\r\nLOCATION:Studio\r\nEND:VEVENT\r\nBEGIN:VEVENT\r\nUID:t2\r\nDTSTAMP:%sT000000Z\r\nDTSTART;VALUE=DATE:%s\r\nDTEND;VALUE=DATE:%s\r\nSUMMARY:Focus day\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n' \
  "$day" "$day" "$day" "$day" "$day" "$next" >"$data/agenda.ics"
printf '{"version":1,"tasks":[{"id":"a","text":"Read the chapter","done":false,"created":"2026-12-04T09:00:00"},{"id":"b","text":"Send the draft","done":true,"created":"2026-12-04T09:05:00"}]}' >"$data/tasks.json"
chmod 600 "$data/tasks.json"

dbus-send --session --type=method_call --dest=org.freedesktop.Notifications /org/freedesktop/Notifications \
  org.freedesktop.Notifications.Notify string:"ZeroOS test" uint32:0 string:"" string:"Backup finished" \
  string:"Restic snapshot saved" array:string: dict:string:variant: int32:1000
sleep 3
shot today-bar

bar='panels().filter(function(p){return p.location=="top"&&p.screen==0})[0]'
dockp='panels().filter(function(p){return p.location=="bottom"})[0]'
top=$(script "var w=$bar.widgets(\"org.zeroos.today\")[0]; print(w?w.id:\"\")")
if [[ -n "$top" ]]; then pass "Today (clock and bell) sits in the first display's status bar"; else fail "no Today applet in the status bar"; fi
# The dock's Today button is a second hub in the dock panel, so it opens above the button (OS-254).
id=$(script "var w=$dockp.widgets(\"org.zeroos.today\")[0]; print(w?w.id:\"\")")
echo "INFO dock Today applet id: $id"
if [[ -n "$id" ]]; then pass "Today button sits in the dock panel"; else fail "no Today applet in the dock panel"; fi
shortcut=$(script "print($dockp.widgets(\"org.zeroos.today\")[0].globalShortcut)")
if [[ "$shortcut" == "Meta+W" ]]; then pass "Meta+W is the dock Today's shortcut"; else fail "Today shortcut is '$shortcut'"; fi
popup=$(kreadconfig6 --file plasmanotifyrc --group Notifications --key PopupPosition)
if [[ "$popup" == "BottomCenter" ]]; then pass "notification popups at the bottom centre"; else fail "notification popup position '$popup'"; fi

dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/plasmashell \
  org.kde.kglobalaccel.Component.invokeShortcut "string:activate widget $id"
sleep 5
shot today-open
echo "INFO check today-open.png by eye: above the dock's Today button; Active Task 'ZeroAI is not running yet'; Agenda 'Focus day' (all day) and 'Late review 23:00, Studio', Tasks with one checked, Notifications 'Backup finished', Music 'Nothing playing'; Weather and News 'No ... source connected yet'; today-bar.png: the test notification at the bottom centre"
rm -f "$data/agenda.ics" "$data/tasks.json"
