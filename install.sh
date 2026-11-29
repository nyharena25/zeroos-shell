#!/usr/bin/env bash
# Install the ZeroOS shell into a data prefix.
#   ./install.sh            -> ~/.local/share  (development, OS-41)
#   BIN_DIR=/usr/bin AUTOSTART_DIR=/etc/xdg/autostart ./install.sh /usr/share
#                           -> the image (zeroos-image runs this at build time, OS-38)
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
data=${1:-${XDG_DATA_HOME:-$HOME/.local/share}}
bin_dir=${BIN_DIR:-$HOME/.local/bin}
autostart_dir=${AUTOSTART_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/autostart}

install -Dm755 "$here/session/zeroos-shell-firstrun" "$bin_dir/zeroos-shell-firstrun"
install -Dm644 "$here/session/org.zeroos.shell-firstrun.desktop" "$autostart_dir/org.zeroos.shell-firstrun.desktop"

wallpaper="$here/theme/wallpapers/ZeroOS/contents/images/2560x1440.png"
[[ -f "$wallpaper" ]] || python3 -I "$here/tools/make-wallpaper.py" "$wallpaper"

install -Dm644 "$here/theme/color-schemes/ZeroOS.colors" "$data/color-schemes/ZeroOS.colors"
install -Dm644 "$here/theme/icons/zeroos-logo.svg" "$data/icons/hicolor/scalable/apps/zeroos-logo.svg"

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
