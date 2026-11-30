#!/usr/bin/env bash
# Install the ZeroOS shell into a data prefix.
#   ./install.sh            -> ~/.local/share  (development, OS-41)
#   BIN_DIR=/usr/bin SYSTEMD_USER_DIR=/usr/lib/systemd/user XDG_DEFAULTS_DIR=/etc/xdg \
#     ./install.sh /usr/share
#                           -> the image (zeroos-image runs this at build time, OS-38)
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
data=${1:-${XDG_DATA_HOME:-$HOME/.local/share}}
bin_dir=${BIN_DIR:-$HOME/.local/bin}

# Spaces (zeroos-spaces.md, OS-39, OS-66): KWin defaults, no code at login. Installed only with
# XDG_DEFAULTS_DIR (the image sets /etc/xdg; dev/smoke.sh a folder on its XDG_CONFIG_DIRS): a
# development install into the home folder cannot provide system defaults.
if [[ -n "${XDG_DEFAULTS_DIR:-}" ]]; then
  install -Dm644 "$here/spaces/kwinrc" "$XDG_DEFAULTS_DIR/kwinrc"
  install -Dm644 "$here/spaces/kwinrulesrc" "$XDG_DEFAULTS_DIR/kwinrulesrc"
fi

# GPU helper (zeroos-status-bar.md): the binary once `just build-helpers` has built it. Its user
# unit and D-Bus activation file go in only with SYSTEMD_USER_DIR (the image sets it to
# /usr/lib/systemd/user): the unit hides home folders, so it cannot start a binary from one.
helper="$here/helpers/zeroos-gpu-status/target/release/zeroos-gpu-status"
if [[ -x "$helper" ]]; then
  install -Dm755 "$helper" "$bin_dir/zeroos-gpu-status"
  if [[ -n "${SYSTEMD_USER_DIR:-}" ]]; then
    for f in zeroos-gpu-status.service:"$SYSTEMD_USER_DIR" org.zeroos.GpuStatus1.service:"$data/dbus-1/services"; do
      mkdir -p "${f#*:}"
      sed "s#@BINDIR@#$bin_dir#" "$here/helpers/zeroos-gpu-status/data/${f%%:*}" >"${f#*:}/${f%%:*}"
      chmod 644 "${f#*:}/${f%%:*}"
    done
  fi
else
  echo "note: zeroos-gpu-status not built (just build-helpers); the GPU chip will show '—'" >&2
fi

# ZeroAI KRunner runner (zeroos-krunner-zeroai.md): binary, KRunner plugin file and D-Bus
# activation file. With SYSTEMD_USER_DIR (the image) the activation goes through the sandboxed
# user unit; without it the SystemdService line is dropped and the session bus starts the binary.
runner="$here/krunner/target/release/zeroos-krunner-zeroai"
if [[ -x "$runner" ]]; then
  install -Dm755 "$runner" "$bin_dir/zeroos-krunner-zeroai"
  install -Dm644 "$here/krunner/data/org.zeroos.zeroai-runner.desktop" \
    "$data/krunner/dbusplugins/org.zeroos.zeroai-runner.desktop"
  mkdir -p "$data/dbus-1/services"
  if [[ -n "${SYSTEMD_USER_DIR:-}" ]]; then
    mkdir -p "$SYSTEMD_USER_DIR"
    sed "s#@BINDIR@#$bin_dir#" "$here/krunner/data/zeroos-krunner-zeroai.service" \
      >"$SYSTEMD_USER_DIR/zeroos-krunner-zeroai.service"
    sed "s#@BINDIR@#$bin_dir#" "$here/krunner/data/org.zeroos.ZeroAIRunner.service" \
      >"$data/dbus-1/services/org.zeroos.ZeroAIRunner.service"
    chmod 644 "$SYSTEMD_USER_DIR/zeroos-krunner-zeroai.service"
  else
    sed -e "s#@BINDIR@#$bin_dir#" -e '/^SystemdService=/d' "$here/krunner/data/org.zeroos.ZeroAIRunner.service" \
      >"$data/dbus-1/services/org.zeroos.ZeroAIRunner.service"
  fi
  chmod 644 "$data/dbus-1/services/org.zeroos.ZeroAIRunner.service"
else
  echo "note: zeroos-krunner-zeroai not built (just build-helpers); KRunner has no ZeroAI runner" >&2
fi

wallpaper="$here/theme/wallpapers/ZeroOS/contents/images/2560x1440.png"
[[ -f "$wallpaper" ]] || python3 -I "$here/tools/make-wallpaper.py" "$wallpaper"

install -Dm644 "$here/theme/color-schemes/ZeroOS.colors" "$data/color-schemes/ZeroOS.colors"
install -Dm644 "$here/theme/icons/zeroos-logo.svg" "$data/icons/hicolor/scalable/apps/zeroos-logo.svg"
install -Dm644 "$here/theme/icons/zeroai-logo.svg" "$data/icons/hicolor/scalable/apps/zeroai-logo.svg"

# Replace one ZeroOS package folder; refuses any destination that is not a ZeroOS package.
copy_tree() {
  case "$2" in */ZeroOS|*/org.zeroos.*) ;; *) echo "refusing to replace $2" >&2; exit 1 ;; esac
  rm -rf -- "$2"
  mkdir -p "$(dirname "$2")"
  cp -r "$1" "$2"
}
copy_tree "$here/theme/desktoptheme/ZeroOS"              "$data/plasma/desktoptheme/ZeroOS"
copy_tree "$here/theme/look-and-feel/org.zeroos.desktop" "$data/plasma/look-and-feel/org.zeroos.desktop"
copy_tree "$here/theme/wallpapers/ZeroOS"                "$data/wallpapers/ZeroOS"
for applet in "$here"/plasmoids/*/; do
  copy_tree "${applet%/}" "$data/plasma/plasmoids/$(basename "$applet")"
done
for script in "$here"/kwin/scripts/*/; do
  copy_tree "${script%/}" "$data/kwin/scripts/$(basename "$script")"
done
echo "installed into $data"
