#!/usr/bin/env bash
# Create the Fedora 45 development box for the ZeroOS shell (OS-41).
# Needs podman and distrobox on the host. Untested until they are installed.
set -euo pipefail

box=zeroos-dev
image=registry.fedoraproject.org/fedora-toolbox:45

packages=(
  # Plasma 6.8 and the tools to run and inspect it nested
  plasma-workspace kwin plasma-sdk plasma-systemmonitor ksystemstats spectacle dbus-daemon
  dolphin konsole kate
  # Building plasmoids, KRunner plugins and KCMs
  cmake extra-cmake-modules gcc-c++ qt6-qtbase-devel qt6-qtdeclarative-devel
  libplasma-devel kf6-krunner-devel kf6-kconfig-devel kf6-kcmutils-devel kf6-ki18n-devel
  # zeroai-avatar (Rust and Bevy on Wayland with Vulkan)
  rust cargo wayland-devel libxkbcommon-devel vulkan-loader-devel mesa-vulkan-drivers
  alsa-lib-devel systemd-devel
)

if distrobox list | grep -q " ${box} "; then
  echo "box '${box}' already exists"
else
  distrobox create --name "${box}" --image "${image}" --yes
fi

distrobox enter "${box}" -- sudo dnf install -y "${packages[@]}"
echo "done: run dev/nested-plasma.sh"
