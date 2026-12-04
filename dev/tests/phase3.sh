# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Phase 3 checks: Spaces (OS-39) and the layout engine (org.zeroos.layouts), on real windows.
# Runs inside the smoke session; reads KWin state through scripts whose output lands in kwin.log.
set -u
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }
shot() { spectacle --background --nonotify --fullscreen --output "$out/$1.png" >/dev/null 2>&1 || true; }
shortcut() {
  dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/kwin \
    org.kde.kglobalaccel.Component.invokeShortcut "string:$1"; sleep 1
}
n=0
kwin_js() {  # kwin_js 'JS CODE': run a one-off KWin script
  n=$((n + 1))
  local f; f=$(mktemp --suffix=.js); printf '%s\n' "$1" >"$f"
  local id
  id=$(dbus-send --session --print-reply --dest=org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript \
       "string:$f" "string:zeroos-test-$n" | awk '/int32/ {print $2}')
  dbus-send --session --print-reply --dest=org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.run >/dev/null
  sleep 0.5
  dbus-send --session --print-reply --dest=org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript \
    "string:zeroos-test-$n" >/dev/null
}
dump() {  # dump TAG: one line per normal window, then read them back
  kwin_js "workspace.windowList().filter(w => w.normalWindow).forEach(w => console.log(['ZWIN', '$1', w.resourceClass,
    w.frameGeometry.x, w.frameGeometry.y, w.frameGeometry.width, w.frameGeometry.height, w.minimized,
    w.desktops.map(d => d.name).join('+')].join('|')));"
  sleep 0.5
  grep -ao "ZWIN|$1|.*" "$out/kwin.log" | sed 's/"$//'
}
activate() { kwin_js "const w = workspace.windowList().find(w => w.normalWindow && w.resourceClass.includes('$1')); if (w) { workspace.activeWindow = w; }"; }
minimize() { kwin_js "const w = workspace.windowList().find(w => w.normalWindow && w.resourceClass.includes('$1')); if (w) { w.minimized = $2; }"; }
no_overlap() {  # stdin: dump lines; succeeds when no two visible windows intersect
  awk -F'|' '$8 == "false" { x[NR]=$4; y[NR]=$5; w[NR]=$6; h[NR]=$7 }
    END { for (i in x) for (j in x) if (i < j && x[i] < x[j]+w[j] && x[j] < x[i]+w[i] && y[i] < y[j]+h[j] && y[j] < y[i]+h[i]) bad=1; exit bad }'
}
desktop_names() {
  dbus-send --session --print-reply --dest=org.kde.KWin /VirtualDesktopManager org.freedesktop.DBus.Properties.Get \
    string:org.kde.KWin.VirtualDesktopManager string:desktops | sed -n 's/.*string "\(.*\)"/\1/p' | awk 'NR % 2 == 0' | paste -sd,
}

# 1. Spaces from the KWin defaults in spaces/ (V-SH40, V-SH99): six named desktops, nothing written to
#    the user's kwinrc until the owner changes a desktop (OS-66).
names=$(desktop_names)
[[ "$names" == "Home,Development,Research,Creative,Personal,Cloud" ]] && pass "spaces: $names" || fail "spaces: '$names'"
if grep -q '^\[Desktops\]' "$XDG_CONFIG_HOME/kwinrc" 2>/dev/null; then
  fail "defaults copied into the user's kwinrc"
else
  pass "defaults stay system-wide (user kwinrc has no [Desktops])"
fi

# Konsole's rule opens it on Development (V-SH41); Kate has no rule (OS-222) and is only a second
# test window here, so the test works on Development and every window shares that Space.
shortcut "Switch to Desktop 2"

# 2. Real windows
konsole >/dev/null 2>&1 &
kate -n >/dev/null 2>&1 &
dolphin --new-window >/dev/null 2>&1 &
sleep 8
start=$(dump start)
count=$(wc -l <<<"$start")
[[ "$count" -ge 3 ]] && pass "three windows open ($count)" || fail "windows open: $count"
if grep -q 'konsole|.*|Development$' <<<"$start" && grep -q 'kate|.*|Development$' <<<"$start"; then
  pass "rules: Konsole on Development by its rule, Kate on the current Space"
else
  fail "rules: $(cut -d'|' -f3,9 <<<"$start" | paste -sd' ')"
fi

# 3. Split: the two front windows side by side, same height, no overlap
activate kate; activate konsole
shortcut "ZeroOS Split"
split=$(dump split)
front=$(grep -E 'konsole|kate' <<<"$split")
if [[ $(wc -l <<<"$front") -eq 2 ]] && no_overlap <<<"$front" && [[ $(cut -d'|' -f5,7 <<<"$front" | sort -u | wc -l) -eq 1 ]]; then
  pass "split: $(cut -d'|' -f3-7 <<<"$front" | paste -sd' ')"
else fail "split: $(paste -sd' ' <<<"$front")"; fi
shot phase3-split

# 4. Grid: all three, no overlap
shortcut "ZeroOS Grid"
grid=$(dump grid)
no_overlap <<<"$grid" && pass "grid without overlap: $(cut -d'|' -f3-7 <<<"$grid" | paste -sd' ')" || fail "grid overlaps: $(paste -sd' ' <<<"$grid")"
shot phase3-grid

# 5. Connected group: konsole + kate minimise together, dolphin does not
activate konsole; shortcut "ZeroOS Toggle Group"
activate kate; shortcut "ZeroOS Toggle Group"
minimize konsole true; sleep 1
state=$(dump groupmin)
if grep -q 'kate.*|true|' <<<"$state" && grep -q 'dolphin.*|false|' <<<"$state"; then pass "group minimises together, others untouched"
else fail "group minimise: $(cut -d'|' -f3,8 <<<"$state" | paste -sd' ')"; fi
minimize konsole false; sleep 1
grep -q 'kate.*|false|' <<<"$(dump grouprestore)" && pass "group restores together" || fail "group restore"

# 6. Organized preset: a new window re-grids the Space
shortcut "ZeroOS Preset Organized"
kwrite >/dev/null 2>&1 || konsole >/dev/null 2>&1 &
sleep 6
org=$(dump organized)
[[ $(grep -c '|false|' <<<"$org") -ge 4 ]] && no_overlap <<<"$org" && pass "organized re-grids $(grep -c '|false|' <<<"$org") windows" \
  || fail "organized: $(cut -d'|' -f3-8 <<<"$org" | paste -sd' ')"
shot phase3-organized
shortcut "ZeroOS Preset Traditional"

# 7. Switch to Space 3
shortcut "Switch to Desktop 3"; sleep 1
current=$(dbus-send --session --print-reply --dest=org.kde.KWin /VirtualDesktopManager org.freedesktop.DBus.Properties.Get \
  string:org.kde.KWin.VirtualDesktopManager string:current | sed -n 's/.*string "\(.*\)"/\1/p')
second=$(dbus-send --session --print-reply --dest=org.kde.KWin /VirtualDesktopManager org.freedesktop.DBus.Properties.Get \
  string:org.kde.KWin.VirtualDesktopManager string:desktops | sed -n 's/.*string "\(.*\)"/\1/p' | sed -n 5p)
[[ -n "$current" && "$current" == "$second" ]] && pass "switched to Space 3" || fail "switch: current=$current third=$second"
shot phase3-space3
