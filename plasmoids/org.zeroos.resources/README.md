# org.zeroos.resources: resource chips

Status-bar plasmoid with CPU, RAM, GPU and VRAM chips. Design:
`ZeroOS/docs/os/components/zeroos-status-bar.md` (OS-38, OS-40, OS-73, OS-187). Status: aligned.
Maintainer: the owner ([MAINTAINERS.md](../../MAINTAINERS.md)).

## Behaviour

| Chip | Source | Update |
|---|---|---|
| CPU | `ksystemstats` sensor `cpu/all/usage` | At most every 2 s |
| RAM | `ksystemstats` sensor `memory/physical/usedPercent` | At most every 2 s |
| GPU | `zeroos-gpu-status` over D-Bus (`org.zeroos.GpuStatus1`) | When the helper's properties change (sysfs every 3 s, NVML at most every 15 s while awake) |
| VRAM | Same helper; shown only while the GPU is `active` | Same |

GPU chip values: a percentage while the dGPU is awake; "asleep" while it is suspended (it is never
woken to read it, OS-40); "—" when the helper is not running, the GPU is awake without a reading,
or there is no NVIDIA GPU. The tooltip says which.

## How

`DBus.Properties` reads the helper's four properties and follows `PropertiesChanged`; its first
read starts the helper by D-Bus activation. A `DBusServiceWatcher` re-reads them when the helper
reappears. The module wraps typed values (`UINT32`, `STRING`), so values are read through `.value`.
No command, no executable engine (OS-64).

## Test

`TESTS=gpu-chip dev/smoke.sh` (after `just build-helpers`): QML errors, the helper's `State`, and
screenshots without and with the helper (`gpu-off.png`, `gpu-on.png`).
