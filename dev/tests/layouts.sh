# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Layouts version 2 (ZeroOS zeroos-layouts.md section 17, OS-227, OS-142): V-SH72 and V-SH57.
# Development first opens three Konsole windows as a normal desktop, arranging nothing (OS-253).
# Then on Development and on Research: Master-Stack leaves 6 px gaps and gives the
# main window 68 % of the width on Development and 58 % on Research (ratios from the script's
# configuration in the shipped kwinrc). The script is then unloaded and loaded again, which stands in
# for a KWin restart in the nested session (a real restart ends it), and Master-Stack runs again.
# Focus centres the active window at 75 %. A KWin restart and a new login on the laptop stay manual.
# Screenshots: layouts-master-development.png, layouts-master-research.png, layouts-focus.png.
# Run: TESTS=layouts dev/smoke.sh
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }
shot() { spectacle --background --nonotify --fullscreen --output "$out/$1.png" >/dev/null 2>&1 || true; }
shortcut() {
  dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/kwin \
    org.kde.kglobalaccel.Component.invokeShortcut "string:$1"; sleep 1
}
scripting() { dbus-send --session --print-reply --dest=org.kde.KWin /Scripting "org.kde.kwin.Scripting.$1" "${@:2}"; }
n=0
kwin_js() {  # kwin_js 'JS CODE': run a one-off KWin script
  n=$((n + 1))
  local f id; f=$(mktemp --suffix=.js); printf '%s\n' "$1" >"$f"
  id=$(scripting loadScript "string:$f" "string:zeroos-layouts-test-$n" | awk '/int32/ {print $2}')
  dbus-send --session --print-reply --dest=org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.run >/dev/null
  sleep 0.5
  scripting unloadScript "string:zeroos-layouts-test-$n" >/dev/null
}
# Prints the work area, then one line per visible normal window on the current Space.
dump() {
  kwin_js "const a = workspace.clientArea(KWin.MaximizeArea, workspace.activeScreen, workspace.currentDesktop);
    console.log(['ZLAY', '$1', 'area', a.x, a.y, a.width, a.height].join('|'));
    workspace.windowList().filter(w => w.normalWindow && !w.minimized && w.desktops.includes(workspace.currentDesktop))
      .forEach(w => console.log(['ZLAY', '$1', w.resourceClass, w.frameGeometry.x, w.frameGeometry.y,
        w.frameGeometry.width, w.frameGeometry.height].join('|')));"
  sleep 0.5
  grep -ao "ZLAY|$1|[^\"]*" "$out/kwin.log"
}
# check RATIO (stdin: dump lines): main window at the ratio, 6 px gaps at the edges, between the
# columns and between the stacked windows (±1 px for rounding).
check() {
  awk -F'|' -v want="$1" '
    function off(v, t) { return v < t - 1 || v > t + 1 }
    $3 == "area" { ax=$4; ay=$5; aw=$6; ah=$7; next }
    { n++; x[n]=$4; y[n]=$5; w[n]=$6; h[n]=$7; if (!m || w[n] > w[m]) m=n }
    END {
      if (n < 3) { print "only " n " windows"; exit 1 }
      ratio = w[m] / (aw - 18); bad = 0
      if (ratio < want - 0.01 || ratio > want + 0.01) { print "ratio " ratio; bad=1 }
      if (off(x[m] - ax, 6) || off(y[m] - ay, 6) || off(ay + ah - (y[m] + h[m]), 6)) { print "main edge gaps"; bad=1 }
      k = 0
      for (i = 1; i <= n; i++) if (i != m) {
        if (off(x[i] - (x[m] + w[m]), 6)) { print "column gap " x[i] - (x[m] + w[m]); bad=1 }
        if (off(ax + aw - (x[i] + w[i]), 6)) { print "right edge gap"; bad=1 }
        k++; sy[k]=y[i]; sh[k]=h[i]
      }
      for (i = 1; i <= k; i++) { nx = 0
        for (j = 1; j <= k; j++) if (sy[j] > sy[i] && (!nx || sy[j] < sy[nx])) nx = j
        if (nx && off(sy[nx] - (sy[i] + sh[i]), 6)) { print "stack gap " sy[nx] - (sy[i] + sh[i]); bad=1 } }
      printf "main %d px of %d, ratio %.3f, %d windows\n", w[m], aw - 18, ratio, n
      exit bad
    }'
}
master() {  # master TAG RATIO [SHOT]
  shortcut "ZeroOS Master-Stack"; sleep 1
  local d r
  d=$(dump "$1")
  if r=$(check "$2" <<<"$d"); then pass "V-SH72 $1: $r"
  else fail "V-SH72 $1: $(paste -sd' ' <<<"$r") / $(cut -d'|' -f3-7 <<<"$d" | paste -sd' ')"; fi
  [[ -n "${3:-}" ]] && shot "$3"
}

if grep -q '^MasterRatio_5a3f6b10-0000-4000-8000-000000000002=0.68$' "$here/spaces/kwinrc" \
   && grep -q '^MasterRatio_5a3f6b10-0000-4000-8000-000000000003=0.58$' "$here/spaces/kwinrc"; then
  pass "kwinrc ships the Development and Research ratios"
else fail "kwinrc has no Master-Stack ratios"; fi

shortcut "Switch to Desktop 2"
for _ in 1 2 3; do konsole >/dev/null 2>&1 & sleep 2; done
sleep 4
# Development is a normal desktop (OS-253): opening windows arranges nothing until a pattern runs.
arranged=$(grep -acE 'zeroos-layouts: (split|grid|overlap|master-stack|focus)' "$out/kwin.log")
opened=$(dump development-opened)
if [[ "$arranged" -eq 0 ]] && ! check 0.68 <<<"$opened" >/dev/null; then
  pass "Development opens windows as a normal desktop: nothing arranged ($(grep -c . <<<"$opened") lines)"
else fail "Development arranged on its own: $arranged pattern runs / $(cut -d'|' -f3-7 <<<"$opened" | paste -sd' ')"; fi
shot layouts-development-opened
master development 0.68 layouts-master-development

# Move the three windows to Research and switch there.
kwin_js "const r = workspace.desktops[2]; workspace.windowList().filter(w => w.normalWindow).forEach(w => { w.desktops = [r]; });"
shortcut "Switch to Desktop 3"; sleep 1
master research 0.58 layouts-master-research

# Stand-in for a KWin restart: unload the layout script and let KWin load its enabled scripts again.
scripting unloadScript string:org.zeroos.layouts >/dev/null
sleep 1
scripting start >/dev/null
sleep 2
loads=$(grep -ac 'zeroos-layouts: loaded' "$out/kwin.log")
if [[ "$loads" -ge 2 ]]; then pass "layout script loaded again ($loads loads)"; else fail "layout script loads: $loads"; fi
master research-reloaded 0.58
kwin_js "const d = workspace.desktops[1]; workspace.windowList().filter(w => w.normalWindow).forEach(w => { w.desktops = [d]; });"
shortcut "Switch to Desktop 2"; sleep 1
master development-reloaded 0.68

# Focus (V-SH57): the active window centred at 75 % of the area.
shortcut "ZeroOS Focus"; sleep 1
kwin_js "const a = workspace.clientArea(KWin.MaximizeArea, workspace.activeScreen, workspace.currentDesktop), w = workspace.activeWindow;
  console.log(['ZFOCUS', a.x, a.y, a.width, a.height, w.frameGeometry.x, w.frameGeometry.y, w.frameGeometry.width, w.frameGeometry.height].join('|'));"
sleep 0.5
f=$(grep -ao 'ZFOCUS|[^"]*' "$out/kwin.log" | tail -1)
if awk -F'|' '{ cx = $6 + $8 / 2 - ($2 + $4 / 2); cy = $7 + $9 / 2 - ($3 + $5 / 2);
  exit !(cx*cx <= 4 && cy*cy <= 4 && ($8/$4 - 0.75)^2 < 0.0001 && ($9/$5 - 0.75)^2 < 0.0001) }' <<<"$f"; then
  pass "V-SH57 focus centred at 75 %: $f"
else fail "V-SH57 focus: $f"; fi
shot layouts-focus
pkill -x konsole 2>/dev/null
