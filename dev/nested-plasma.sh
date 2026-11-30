#!/usr/bin/env bash
# Open a nested Plasma session in a window on the host's Wayland session (OS-41).
# Runs inside the 'zeroos-dev' box when called from the host. Untested until the box exists.
set -euo pipefail

width=${WIDTH:-1600}
height=${HEIGHT:-900}

if [[ ! -e /run/.containerenv ]]; then
  exec distrobox enter zeroos-dev -- "$0" "$@"
fi

# A separate bus, config and data home, so the nested session never touches the host's files.
# Install the shell into the same data home first: XDG_DATA_HOME=... ./install.sh
nested=${ZEROOS_NESTED_HOME:-$HOME/.cache/zeroos-nested}
export XDG_CONFIG_HOME="$nested/config"
export XDG_DATA_HOME="$nested/data"
mkdir -p "${XDG_CONFIG_HOME}" "${XDG_DATA_HOME}"
# startplasma adds the look-and-feel's kdedefaults layer to the config path; do the same.
# Install with XDG_DEFAULTS_DIR="$nested/xdg-defaults" to get the Spaces defaults (spaces/).
export XDG_CONFIG_DIRS="$XDG_CONFIG_HOME/kdedefaults:$nested/xdg-defaults:${XDG_CONFIG_DIRS:-/etc/xdg}"
export QT_QPA_PLATFORMTHEME=kde   # as startplasma does, so applications follow the colour scheme

exec dbus-run-session kwin_wayland --width "${width}" --height "${height}" \
  --exit-with-session plasmashell
