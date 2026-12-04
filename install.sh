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
  install -Dm644 "$here/spaces/kglobalshortcutsrc" "$XDG_DEFAULTS_DIR/kglobalshortcutsrc"
  install -Dm644 "$here/spaces/plasmanotifyrc" "$XDG_DEFAULTS_DIR/plasmanotifyrc"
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

# Compiled QML modules (zeroos-files.md, OS-237), once `just qml-modules` has built them. They go
# to QML_INSTALL_DIR (the image passes its system QML folder; the nested sessions a folder they
# put on QML_IMPORT_PATH); without it they are not installed.
for module in "$here"/build/qml/*/qml/org/zeroos/*/; do
  [[ -d "$module" && -n "${QML_INSTALL_DIR:-}" ]] || continue
  dest="$QML_INSTALL_DIR/org/zeroos/$(basename "$module")"
  mkdir -p "$dest"
  install -m644 "$module/qmldir" "$module"/*.qmltypes "$dest/"
  install -m755 "$module"/*.so "$dest/"
done
if [[ -z "${QML_INSTALL_DIR:-}" ]]; then
  echo "note: QML_INSTALL_DIR not set; compiled QML modules (Today hub files) not installed" >&2
elif ! compgen -G "$here/build/qml/*/qml/org/zeroos/*/qmldir" >/dev/null; then
  echo "note: compiled QML modules not built (just qml-modules); the Today hub shows no tasks or agenda" >&2
fi

wallpaper="$here/theme/wallpapers/ZeroOS/contents/images/2560x1440.png"
# Generators (tools/zeroos-gen, Rust; `just build-helpers` builds it).
gen="$here/tools/zeroos-gen/target/release/zeroos-gen"
if [[ ! -f "$wallpaper" ]]; then
  if [[ -x "$gen" ]]; then "$gen" wallpaper "$wallpaper"; else echo "note: zeroos-gen not built (just build-helpers); no wallpaper generated" >&2; fi
fi

# Theme version 2 (zeroos-theme.md section 17, OS-223): four colour schemes, Plasma styles,
# window decorations and look-and-feels, plus the version 1 names kept as the Carbon Dusk alias.
for scheme in "$here"/theme/color-schemes/*.colors; do
  install -Dm644 "$scheme" "$data/color-schemes/$(basename "$scheme")"
done
install -Dm644 "$here/theme/icons/zeroos-logo.svg" "$data/icons/hicolor/scalable/apps/zeroos-logo.svg"
install -Dm644 "$here/theme/icons/zeroai-logo.svg" "$data/icons/hicolor/scalable/apps/zeroai-logo.svg"
install -Dm644 "$here/theme/icons/zeroai-logo.svg" "$data/icons/hicolor/scalable/apps/org.zeroos.zeroai.svg"

# ZeroAI application (ZeroAI-app sibling checkout): install the binary and desktop entry when
# built, so the top-bar pill, the dock and the Home card start it through KIO, never a shell.
# It is a resident surface under the status bar (AG-293): the first launch shows it, a second
# launch shows or hides it. --windowed is for development only and is not used here.
zeroai_bin=""
for candidate in "${ZEROAI_APP_BIN:-}" \
  "$here/../ZeroAI-app/target/release/zeroai-app" \
  "$here/../ZeroAI-app/target/debug/zeroai-app"; do
  if [[ -n "$candidate" && -x "$candidate" ]]; then
    zeroai_bin="$candidate"
    break
  fi
done
if [[ -n "$zeroai_bin" ]]; then
  if [[ ! -x "$bin_dir/zeroai-app" || "$zeroai_bin" -nt "$bin_dir/zeroai-app" ]]; then
    install -Dm755 "$zeroai_bin" "$bin_dir/zeroai-app"
  fi
fi
zeroai_desktop_src="$here/../ZeroAI-app/packaging/desktop/org.zeroos.zeroai.app.desktop"
if [[ -f "$zeroai_desktop_src" && -x "$bin_dir/zeroai-app" ]]; then
  mkdir -p "$data/applications"
  sed -e "s#^Exec=.*#Exec=$bin_dir/zeroai-app#" \
      -e "s#^Icon=.*#Icon=zeroai-logo#" \
      "$zeroai_desktop_src" >"$data/applications/org.zeroos.zeroai.app.desktop"
  chmod 644 "$data/applications/org.zeroos.zeroai.app.desktop"
fi

# Replace one ZeroOS package folder; refuses any destination that is not a ZeroOS package.
copy_tree() {
  case "$2" in */ZeroOS|*/ZeroOS[A-Z]*|*/org.zeroos.*) ;; *) echo "refusing to replace $2" >&2; exit 1 ;; esac
  rm -rf -- "$2"
  mkdir -p "$(dirname "$2")"
  cp -r "$1" "$2"
}
for style in "$here"/theme/desktoptheme/*/; do
  copy_tree "${style%/}" "$data/plasma/desktoptheme/$(basename "$style")"
done
for lnf in "$here"/theme/look-and-feel/*/; do
  copy_tree "${lnf%/}" "$data/plasma/look-and-feel/$(basename "$lnf")"
done
for deco in "$here"/theme/aurorae/*/; do
  copy_tree "${deco%/}" "$data/aurorae/themes/$(basename "$deco")"
done
copy_tree "$here/theme/wallpapers/ZeroOS"                "$data/wallpapers/ZeroOS"
for applet in "$here"/plasmoids/*/; do
  copy_tree "${applet%/}" "$data/plasma/plasmoids/$(basename "$applet")"
done
for script in "$here"/kwin/scripts/*/; do
  copy_tree "${script%/}" "$data/kwin/scripts/$(basename "$script")"
done
echo "installed into $data"

# Zero's 3D body for Home's stage (zeroos-spacedesk.md section 18.2, OS-255): generated from the
# owner's rigged model by `zeroos-gen avatar` (tools/zeroos-gen) with Qt's balsam (qt6-qtquick3d-devel), into
# $data/zeroos/avatar, and only when the model is newer than the last conversion. The model is not
# in this repository (13 MB); ZEROOS_AVATAR_VRM names it, by default the ZeroOS checkout beside
# this one. Without it, Home shows Zero's full-body image instead.
vrm=${ZEROOS_AVATAR_VRM:-"$here/../ZeroOS/public/ZeroAi Body/zeroai.vrm"}
balsam=${BALSAM:-/usr/lib64/qt6/bin/balsam}
avatar="$data/zeroos/avatar"
if [[ -f "$vrm" && -x "$balsam" && -x "$gen" ]]; then
  if [[ ! -f "$avatar/ZeroAvatar.qml" || "$vrm" -nt "$avatar/ZeroAvatar.qml" || "$gen" -nt "$avatar/ZeroAvatar.qml" ]]; then
    "$gen" avatar "$vrm" "$avatar" "$balsam" \
      || echo "note: Zero's 3D body could not be generated; Home shows her image" >&2
  fi
else
  echo "note: no zeroai.vrm, balsam (qt6-qtquick3d-devel) or zeroos-gen (just build-helpers); Home shows Zero's image instead of her 3D body" >&2
fi
