# org.zeroos.resources: resource chips

Status-bar plasmoid with CPU, RAM, GPU and temperature chips and the Hardware Monitor popover.
Design: `ZeroOS/docs/os/components/zeroos-status-bar.md` version 2 (OS-38, OS-40, OS-73, OS-187,
OS-221, OS-224). Status: aligned.
Maintainer: the owner ([MAINTAINERS.md](../../MAINTAINERS.md)).

## Behaviour

| Chip | Source | Update |
|---|---|---|
| CPU | `ksystemstats` sensor `cpu/all/usage`; ring | At most every 2 s |
| RAM | `memory/physical/used` in GiB, ring from `memory/physical/usedPercent` | At most every 2 s |
| GPU | `zeroos-gpu-status` over D-Bus (`org.zeroos.GpuStatus1`) | When the helper's properties change (sysfs every 3 s, NVML at most every 15 s while awake) |
| Temp | `cpu/all/maximumTemperature` (hottest core, V-SH64); thermometer from cyan (40 °C) to amber (90 °C) | At most every 2 s |

GPU chip: a green dot and "asleep" while the dGPU is suspended (it is never woken to read it,
OS-40); "4060", a percentage and a cyan ring while it is awake; "—" when the helper is not running,
the GPU is awake without a reading, or there is no NVIDIA GPU. The tooltip says which.

A click opens the Hardware Monitor: 2×2 area charts of CPU, RAM, GPU and temperature over the last
60 s (30 samples, one every 2 s). The samples live in memory only; the GPU chart has a gap while the
dGPU is not awake, and it is filled only from the helper's published values, so the popover adds no
NVML call (OS-187, V-SH66).

## How

`DBus.Properties` reads the helper's four properties and follows `PropertiesChanged`; its first
read starts the helper by D-Bus activation. A `DBusServiceWatcher` re-reads them when the helper
reappears. The module wraps typed values (`UINT32`, `STRING`), so values are read through `.value`.
No command, no executable engine (OS-64).

## Test

`TESTS=gpu-chip dev/smoke.sh` (after `just build-helpers`): QML errors, the helper's `State`, and
screenshots without and with the helper (`gpu-off.png`, `gpu-on.png`). `TESTS=status-bar
dev/smoke.sh`: opens the Hardware Monitor and checks that no file is written (V-SH66, file part).
Counting NVML calls with the dGPU awake (V-SH66, NVML part) needs the laptop.
