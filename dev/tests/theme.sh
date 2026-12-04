# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Theme version 2 checks (ZeroOS zeroos-theme.md section 17, OS-223): V-SH62 panel thicknesses,
# V-SH61 the Aurorae window frames, and a screenshot of each of the four themes with a Dolphin
# window. Result lines start with "ZTHEME". Run: TESTS=theme dev/smoke.sh
set -u

# Print KWin's active decoration plugin and theme from its support information.
# $1: label of the theme being checked.
decoration() {
  dbus-send --session --print-reply --dest=org.kde.KWin /KWin org.kde.KWin.supportInformation 2>/dev/null \
    | grep -i -E '^ *(plugin|theme): ' | head -4 | sed "s/^ */ZTHEME V-SH61 $1 decoration /"
}

# V-SH62: thickness of each panel as Plasma keeps it.
dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \
  'string:panels().forEach(function(p){print("panel "+p.location+" thickness="+p.height+" ")})' 2>&1 \
  | grep -o 'panel [a-z]* thickness=[0-9]*' | sed 's/^/ZTHEME V-SH62 /'

dolphin >/dev/null 2>&1 &
sleep 5
decoration desktop
spectacle --background --nonotify --fullscreen --output "$out/theme-desktop.png" >/dev/null 2>&1 || true

for t in carbon light nord violet; do
  plasma-apply-lookandfeel --apply "org.zeroos.$t" >>"$out/theme-apply.log" 2>&1 || echo "ZTHEME apply failed: $t"
  sleep 4
  decoration "$t"
  spectacle --background --nonotify --fullscreen --output "$out/theme-$t.png" >/dev/null 2>&1 || true
done

# Back to the default, so later tests see the usual desktop.
plasma-apply-lookandfeel --apply org.zeroos.desktop >>"$out/theme-apply.log" 2>&1 || true
pkill -x dolphin 2>/dev/null
echo "ZTHEME done"
