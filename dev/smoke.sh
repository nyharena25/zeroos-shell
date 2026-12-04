#!/usr/bin/env bash
# Headless smoke test of the ZeroOS shell (OS-41): installs it into an isolated data home, starts
# KWin's virtual backend with Plasma, applies the ZeroOS look-and-feel and takes a screenshot.
# Run from the host: dev/smoke.sh [OUT_DIR]. Nothing opens on the host's screen.
set -euo pipefail

here=$(cd "$(dirname "$0")/.." && pwd)
out=${1:-$here/build/smoke}

if [[ ! -e /run/.containerenv ]]; then
  exec distrobox enter zeroos-dev -- "$0" "$@"
fi

nested=${ZEROOS_NESTED_HOME:-$HOME/.cache/zeroos-nested}
export XDG_CONFIG_HOME="$nested/smoke-config"
export XDG_DATA_HOME="$nested/smoke-data"
export XDG_STATE_HOME="$nested/smoke-state"
export XDG_CACHE_HOME="$nested/smoke-cache"
# startplasma puts the look-and-feel's kdedefaults layer on the config path; plasmashell
# started directly does not, so do it here.
# The Spaces defaults (spaces/) stand in for /etc/xdg, after the look-and-feel layer.
xdg_defaults="$nested/smoke-xdg"
export XDG_CONFIG_DIRS="$XDG_CONFIG_HOME/kdedefaults:$xdg_defaults:${XDG_CONFIG_DIRS:-/etc/xdg}"
rm -rf -- "$XDG_CONFIG_HOME" "$XDG_STATE_HOME" "$XDG_CACHE_HOME" "$xdg_defaults"   # a first-login session every run
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME" "$XDG_CACHE_HOME" "$out" "$nested/smoke-desktop"
# An empty Desktop folder, so the host's desktop icons stay out of the test.
printf 'XDG_DESKTOP_DIR="%s"\n' "$nested/smoke-desktop" >"$XDG_CONFIG_HOME/user-dirs.dirs"
export PATH="$nested/smoke-bin:$PATH"
# Compiled QML modules go to a folder on QML_IMPORT_PATH, which plasmashell reads.
export QML_IMPORT_PATH="$nested/smoke-qml${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"
QML_INSTALL_DIR="$nested/smoke-qml" BIN_DIR="$nested/smoke-bin" XDG_DEFAULTS_DIR="$xdg_defaults" "$here/install.sh" "$XDG_DATA_HOME" >/dev/null
# Colours, Plasma style, icons and decoration before KWin and Plasma start; the layout needs a
# running plasmashell and is applied inside the session.
plasma-apply-lookandfeel --apply org.zeroos.desktop >"$out/lookandfeel.log" 2>&1 || true

export QT_FORCE_STDERR_LOGGING=1
# startplasma sets this so applications follow the colour scheme; a bare session must too.
export QT_QPA_PLATFORMTHEME=kde
# KWin script print() goes to the kwin_scripting category; tests read it from kwin.log.
export QT_LOGGING_RULES="kwin_scripting.debug=true;js.debug=true;qml.debug=true"

session() {
  plasmashell >"$out/plasmashell.log" 2>&1 &
  sleep "${SETTLE:-10}"
  plasma-apply-lookandfeel --apply org.zeroos.desktop --resetLayout >>"$out/lookandfeel.log" 2>&1 || true
  sleep "${SETTLE:-10}"
  spectacle --background --nonotify --fullscreen --output "$out/desktop.png" >"$out/spectacle.log" 2>&1 || true
  [[ "${ACTIONS:-0}" == 1 ]] && actions
  # TESTS="name1 name2": run dev/tests/<name>.sh inside the session; each writes $out/<name>.log.
  for t in ${TESTS:-}; do
    bash "$here/dev/tests/$t.sh" >"$out/$t.log" 2>&1 || echo "FAIL test script exited non-zero" >>"$out/$t.log"
  done
  kill %1 2>/dev/null || true
}

# ACTIONS=1: exercise what the spine and the ZeroAI pill call, with a screenshot of each.
shot() { spectacle --background --nonotify --fullscreen --output "$out/$1.png" >>"$out/spectacle.log" 2>&1 || true; }
kwin_shortcut() {
  dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/kwin \
    org.kde.kglobalaccel.Component.invokeShortcut "string:$1"
}
actions() {
  local names
  names=$(dbus-send --session --print-reply --dest=org.kde.kglobalaccel /component/kwin \
          org.kde.kglobalaccel.Component.shortcutNames 2>&1)
  for s in "Overview" "Switch to Desktop 1"; do
    if grep -q "\"$s\"" <<<"$names"; then echo "PASS shortcut exists: $s"; else echo "FAIL shortcut missing: $s"; fi
  done >"$out/actions.log"

  kwin_shortcut "Overview"; sleep 3; shot spaces-overview; kwin_shortcut "Overview"; sleep 2

  plasma-systemmonitor --page-name Processes >"$out/systemmonitor.log" 2>&1 &
  local monitor=$!
  sleep 8; shot activity-processes; kill "$monitor" 2>/dev/null || true; sleep 1

  # A stand-in owner of the core's bus name: the pill must turn to "running" within its 10 s poll.
  dbus-test-tool black-hole --session --name=org.zeroos.ZeroAI &
  local fake=$!
  sleep 13; shot zeroai-available; kill "$fake" 2>/dev/null || true
}
export -f actions shot kwin_shortcut
export -f session
export out here

dbus-run-session -- kwin_wayland --virtual --width "${WIDTH:-1600}" --height "${HEIGHT:-900}" --output-count "${OUTPUTS:-1}" \
  --socket zeroos-smoke --exit-with-session "bash -c session" >"$out/kwin.log" 2>&1 || true
ls -l "$out"
