# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# ZeroAI pill (zeroos-status-bar.md, OS-65, OS-186): the plasmoid loads without QML errors and
# follows the bus name org.zeroos.zeroai.Session1. Screenshots: zeroai-absent.png (grey dot) and
# zeroai-present.png (green dot) while a test process owns the name; the text stays "ZeroAI".
set -u
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }
shot() { spectacle --background --nonotify --fullscreen --output "$out/$1.png" >/dev/null 2>&1 || true; }
name=org.zeroos.zeroai.Session1

if grep -E "org\.zeroos\.zeroai.*(rror|is not a type|not installed)" "$out/plasmashell.log"; then
  fail "pill has QML errors in plasmashell.log"
else
  pass "pill loads without QML errors"
fi

shot zeroai-absent
dbus-test-tool black-hole --session --name="$name" &
holder=$!
sleep 2
if dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus \
     org.freedesktop.DBus.NameHasOwner "string:$name" 2>/dev/null | grep -q "boolean true"; then
  pass "test process owns $name"
else
  fail "test process could not own $name"
fi
shot zeroai-present
kill "$holder" 2>/dev/null || true
wait "$holder" 2>/dev/null || true
echo "INFO compare zeroai-absent.png and zeroai-present.png: the pill's dot turns from grey to green; the text stays 'ZeroAI'"
