# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Two outputs (run with OUTPUTS=2): the layout engine arranges only the active output's windows,
# inside that output's area, and leaves the other output alone.
set -u
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }
n=0
kwin_js() {
  n=$((n + 1)); local f; f=$(mktemp --suffix=.js); printf '%s\n' "$1" >"$f"
  local id; id=$(dbus-send --session --print-reply --dest=org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript \
       "string:$f" "string:zeroos-mm-$n" | awk '/int32/ {print $2}')
  dbus-send --session --print-reply --dest=org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.run >/dev/null
  sleep 0.5
  dbus-send --session --print-reply --dest=org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "string:zeroos-mm-$n" >/dev/null
}
shortcut() { dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/kwin \
  org.kde.kglobalaccel.Component.invokeShortcut "string:$1"; sleep 1; }

kwin_js "console.log('ZMM outputs ' + workspace.screens.map(s => s.name + '@' + s.geometry.x + ',' + s.geometry.y + ' ' + s.geometry.width + 'x' + s.geometry.height).join(' '));"
konsole >/dev/null 2>&1 &
kate -n >/dev/null 2>&1 &
dolphin --new-window >/dev/null 2>&1 &
sleep 8
# Kate and Dolphin to the second output, Konsole stays on the first.
kwin_js "const s = workspace.screens[1]; workspace.windowList().filter(w => w.normalWindow && !w.resourceClass.includes('konsole')).forEach(w => workspace.sendClientToScreen(w, s));"
sleep 1
kwin_js "const w = workspace.windowList().find(w => w.normalWindow && w.resourceClass.includes('kate')); workspace.activeWindow = w;"
kwin_js "const k = workspace.windowList().find(w => w.normalWindow && w.resourceClass.includes('konsole')); console.log('ZMM before konsole ' + [k.frameGeometry.x, k.frameGeometry.y, k.frameGeometry.width, k.frameGeometry.height].join(','));"
shortcut "ZeroOS Split"
kwin_js "workspace.windowList().filter(w => w.normalWindow).forEach(w => console.log('ZMM after ' + w.resourceClass + ' ' + w.output.name + ' ' + [w.frameGeometry.x, w.frameGeometry.y, w.frameGeometry.width, w.frameGeometry.height].join(',')));"
sleep 1
log=$(grep -ao "ZMM .*" "$out/kwin.log" | sed 's/"$//')
echo "$log"
outputs=$(grep -o 'ZMM outputs.*' <<<"$log")
second_x=$(sed -n 's/.*@\([0-9]*\),[0-9]* [0-9]*x[0-9]*$/\1/p' <<<"$outputs")
before=$(sed -n 's/^ZMM before konsole //p' <<<"$log")
after_k=$(sed -n 's/^ZMM after org.kde.konsole [^ ]* //p' <<<"$log")
[[ -n "$before" && "$before" == "$after_k" ]] && pass "first output untouched (konsole $after_k)" || fail "konsole moved: $before -> $after_k"
ok=1
while read -r _ _ geo; do
  x=${geo%%,*}
  [[ "$x" -ge "${second_x:-99999}" ]] || ok=0
done < <(grep -E '^ZMM after org.kde.(kate|dolphin)' <<<"$log" | cut -d' ' -f3-)
[[ "$ok" == 1 && -n "$second_x" ]] && pass "split stayed inside the second output (x >= $second_x)" || fail "split left the second output"
spectacle --background --nonotify --fullscreen --output "$out/multimonitor.png" >/dev/null 2>&1 || true
