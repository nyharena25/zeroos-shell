#!/usr/bin/env bash
# Open an interactive nested Plasma session with the ZeroOS shell, in a window on the host's
# Wayland session (OS-41). Runs inside the 'zeroos-dev' box when called from the host.
#
# Every run installs the working tree (./install.sh) into the session's own folders. The first
# run, or RESET=1, also applies the ZeroOS look-and-feel and its panel layout, as a new account
# gets them; later runs keep panel changes made inside the session. Each run first builds the Rust
# helpers (just build-helpers: the GPU chip's helper, the ZeroAI runner, zeroos-gen); cargo rebuilds
# only what changed. SKIP_BUILD=1 skips that step.
# Environment: WIDTH, HEIGHT (default 1600x900), RESET=1, SETTLE (seconds, default 8),
# SKIP_BUILD=1, ZEROOS_NESTED_HOME.
set -euo pipefail

width=${WIDTH:-1600}
height=${HEIGHT:-900}

if [[ ! -e /run/.containerenv ]]; then
  exec distrobox enter zeroos-dev -- "$0" "$@"
fi

here=$(cd "$(dirname "$0")/.." && pwd)

# The session's own bus, config, data, state, cache, binaries and Desktop folder, so it never reads or
# writes the host's settings and does not show the host's ~/Desktop.
nested=${ZEROOS_NESTED_HOME:-$HOME/.cache/zeroos-nested}
export XDG_CONFIG_HOME="$nested/config"
export XDG_DATA_HOME="$nested/data"
export XDG_STATE_HOME="$nested/state"
export XDG_CACHE_HOME="$nested/cache"
xdg_defaults="$nested/xdg-defaults"   # stands in for /etc/xdg (Spaces defaults, spaces/)
desktop_dir="$nested/desktop"
[[ "${RESET:-0}" == 1 ]] && rm -rf -- "$XDG_STATE_HOME"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME" "$XDG_CACHE_HOME" "$desktop_dir"
printf 'XDG_DESKTOP_DIR="%s"\n' "$desktop_dir" >"$XDG_CONFIG_HOME/user-dirs.dirs"
# startplasma adds the look-and-feel's kdedefaults layer to the config path; do the same.
export XDG_CONFIG_DIRS="$XDG_CONFIG_HOME/kdedefaults:$xdg_defaults:${XDG_CONFIG_DIRS:-/etc/xdg}"
export QT_QPA_PLATFORMTHEME=kde   # as startplasma does, so applications follow the colour scheme
export PATH="$nested/bin:$PATH"

# The Rust helpers, so install.sh finds them; a failed build only loses the GPU chip and the runner.
if [[ "${SKIP_BUILD:-0}" != 1 ]]; then
  echo "Building the Rust helpers (just build-helpers; SKIP_BUILD=1 skips)…" >&2
  if ! (cd "$here" && just build-helpers) >"$nested/build-helpers.log" 2>&1; then
    echo "note: just build-helpers failed; see $nested/build-helpers.log" >&2
  fi
fi

# Compiled QML modules go to a folder on QML_IMPORT_PATH, which plasmashell reads.
export QML_IMPORT_PATH="$nested/qml${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"
QML_INSTALL_DIR="$nested/qml" BIN_DIR="$nested/bin" XDG_DEFAULTS_DIR="$xdg_defaults" "$here/install.sh" "$XDG_DATA_HOME" >/dev/null

marker="$XDG_CONFIG_HOME/zeroos-nested-layout-applied"
first=false
if [[ ! -f "$marker" || "${RESET:-0}" == 1 ]]; then
  first=true
  # The box's Fedora defaults switch the look by light or dark preference; ZeroOS sets one look.
  kwriteconfig6 --file kdeglobals --group KDE --key AutomaticLookAndFeel false
  # A reset also forgets Space names and counts changed inside the session, so the six Spaces
  # come back from the defaults in spaces/kwinrc (OS-66).
  if [[ "${RESET:-0}" == 1 && -f "$XDG_CONFIG_HOME/kwinrc" ]]; then
    awk '/^\[/ { skip = ($0 == "[Desktops]") } !skip' "$XDG_CONFIG_HOME/kwinrc" >"$XDG_CONFIG_HOME/kwinrc.new"
    mv "$XDG_CONFIG_HOME/kwinrc.new" "$XDG_CONFIG_HOME/kwinrc"
  fi
  # Colours, Plasma style, icons and wallpaper before KWin and Plasma start.
  plasma-apply-lookandfeel --apply org.zeroos.desktop >/dev/null 2>&1 || true
fi

# Inside KWin: Plasma, then on the first run the panel layout, which needs a running plasmashell.
session() {
  # A development install has no activation file for the GPU helper (its unit is image-only),
  # so start it here when it has been built. It exits by itself within 3 s of its bus going
  # away; the script also stops it from its PID file at once when the session ends.
  if command -v zeroos-gpu-status >/dev/null; then
    zeroos-gpu-status &
    echo $! >"$helper_pid"
  fi
  plasmashell &
  local shell=$!
  if [[ "$first" == true ]]; then
    sleep "${SETTLE:-8}"
    if plasma-apply-lookandfeel --apply org.zeroos.desktop --resetLayout >/dev/null 2>&1; then
      touch "$marker"
    else
      echo "nested-plasma: applying the ZeroOS layout failed; run again with RESET=1" >&2
    fi
  fi
  wait "$shell" || true
}
export -f session
helper_pid="$nested/gpu-helper.pid"
export first marker helper_pid

dbus-run-session kwin_wayland --width "${width}" --height "${height}" \
  --exit-with-session "bash -c session" || true
if [[ -f "$helper_pid" ]]; then
  kill "$(cat "$helper_pid")" 2>/dev/null || true
  rm -f "$helper_pid"
fi
