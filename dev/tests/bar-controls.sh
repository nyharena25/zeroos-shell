# shellcheck shell=bash disable=SC2154  # run by dev/smoke.sh with bash; $out is exported there
# Spaces and layout controls of the status bar (zeroos-status-bar.md, zeroos-layouts.md, OS-126):
# both plasmoids load without QML errors and hold no command engine (V-SH17); the Space switch
# route works; the layout plasmoid re-sends the current Space's saved preset from
# ~/.config/zeroos-layoutsrc to the KWin script on every Space change (V-SH55, read side).
# Clicking the dots and preset buttons with a pointer stays manual (V-SH12).
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; }
shortcut() {
  dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/kwin \
    org.kde.kglobalaccel.Component.invokeShortcut "string:$1"
}
vdm() {
  dbus-send --session --print-reply --dest=org.kde.KWin /VirtualDesktopManager \
    org.freedesktop.DBus.Properties.Get string:org.kde.KWin.VirtualDesktopManager "string:$1"
}
presets_logged() { grep -ac "zeroos-layouts: preset $1" "$out/kwin.log"; }
# Waits up to 10 s for more "preset NAME" lines than BEFORE; prints the time it took.
wait_preset() {
  local name=$1 before=$2 t
  for t in $(seq 1 10); do
    [[ $(presets_logged "$name") -gt $before ]] && { echo "$t"; return 0; }
    sleep 1
  done
  return 1
}

for p in org.zeroos.spaces org.zeroos.layoutengine; do
  if grep -E "$p.*(rror|is not a type|not installed)" "$out/plasmashell.log"; then
    fail "$p has QML errors in plasmashell.log"
  else
    pass "$p loads without QML errors"
  fi
  if grep -rn -E 'executable|plasma5support|dbus-send|"sh ' "$here/plasmoids/$p"; then
    fail "V-SH17: command engine or shell in $p"
  else
    pass "V-SH17: no command engine or shell in $p"
  fi
done

# Space ids: the desktops property lists (position, id, name); ids are the 1st, 3rd, ... strings.
space_ids() { vdm desktops | sed -n 's/.*string "\(.*\)"/\1/p' | awk 'NR % 2 == 1'; }
mapfile -t ids < <(space_ids)
created=""
if [[ ${#ids[@]} -lt 2 ]]; then
  # The bare smoke session has one Space; the five Spaces belong to zeroos-spaces, not this test.
  dbus-send --session --type=method_call --dest=org.kde.KWin /VirtualDesktopManager \
    org.kde.KWin.VirtualDesktopManager.createDesktop uint32:1 string:"Test Space"
  sleep 1
  mapfile -t ids < <(space_ids)
  created=${ids[1]:-}
fi
if [[ ${#ids[@]} -lt 2 ]]; then
  fail "fewer than two Spaces (${#ids[@]})"
  exit 0
fi
printf '[Presets]\n%s=organized\n' "${ids[1]}" >"${XDG_CONFIG_HOME:-$HOME/.config}/zeroos-layoutsrc"

before=$(presets_logged organized)
shortcut "Switch to Desktop 2"; sleep 1
current=$(vdm current | sed -n 's/.*string "\(.*\)"/\1/p')
[[ "$current" == "${ids[1]}" ]] && pass "Space switch route reaches Space 2" || fail "switch: current=$current"
if t=$(wait_preset organized "$before"); then
  pass "V-SH55: Space 2's saved preset (organized) re-sent to the script (${t} s)"
else
  fail "V-SH55: no 'preset organized' after entering Space 2; log: $(grep -a zeroos-layouts "$out/kwin.log" | tail -3 | paste -sd'|')"
fi

before=$(presets_logged traditional)
shortcut "Switch to Desktop 1"
if t=$(wait_preset traditional "$before"); then
  pass "V-SH55: Space 1 (nothing saved) re-sent as traditional (${t} s)"
else
  fail "V-SH55: no 'preset traditional' after entering Space 1; log: $(grep -a zeroos-layouts "$out/kwin.log" | tail -3 | paste -sd'|')"
fi
rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/zeroos-layoutsrc"
if [[ -n "$created" ]]; then
  dbus-send --session --type=method_call --dest=org.kde.KWin /VirtualDesktopManager \
    org.kde.KWin.VirtualDesktopManager.removeDesktop "string:$created"
fi
