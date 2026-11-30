# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# GPU chip (zeroos-status-bar.md, OS-73, OS-187): the resources plasmoid loads without QML errors,
# shows "—" while the helper is absent, and follows the helper's State once it is on the bus.
# Needs `just build-helpers` first. Screenshots: gpu-off.png (no helper), gpu-on.png (helper).
set -u
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }
shot() { spectacle --background --nonotify --fullscreen --output "$out/$1.png" >/dev/null 2>&1 || true; }
prop() {
  dbus-send --session --print-reply --dest=org.zeroos.GpuStatus1 /org/zeroos/GpuStatus \
    org.freedesktop.DBus.Properties.Get string:org.zeroos.GpuStatus1 "string:$1" 2>/dev/null |
    sed -n 's/.*variant *\(string\|uint32\) "\{0,1\}\([^"]*\)"\{0,1\}$/\2/p'
}

if grep -E "org\.zeroos\.resources.*(rror|is not a type|not installed)" "$out/plasmashell.log"; then
  fail "resources plasmoid has QML errors in plasmashell.log"
else
  pass "resources plasmoid loads without QML errors"
fi

if ! command -v zeroos-gpu-status >/dev/null; then
  fail "zeroos-gpu-status not installed (run just build-helpers)"
  exit 0
fi
shot gpu-off
zeroos-gpu-status &
helper=$!
sleep 4
state=$(prop State)
case "$state" in
  none|asleep|unavailable|active) pass "helper publishes State=$state" ;;
  *) fail "helper State not readable (got '$state')" ;;
esac
shot gpu-on
if [[ -e /sys/bus/pci/devices ]]; then
  for d in /sys/bus/pci/devices/*; do
    [[ "$(cat "$d/vendor" 2>/dev/null)" == 0x10de ]] || continue
    echo "INFO $(basename "$d") runtime_status=$(cat "$d/power/runtime_status" 2>/dev/null)"
  done
fi
kill "$helper" 2>/dev/null || true
wait "$helper" 2>/dev/null || true
echo "INFO compare gpu-off.png and gpu-on.png: the GPU chip changes from '—' to the helper's state"
