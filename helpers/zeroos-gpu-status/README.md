# zeroos-gpu-status

A small Rust user service that tells the ZeroOS status bar what the NVIDIA dGPU is doing,
without ever waking it. Design: `ZeroOS/docs/os/components/zeroos-status-bar.md` (OS-73),
with OS-40 (never wake the dGPU to read it), OS-64 (no shell commands from the bar) and OS-187
(NVML at most once per 15 s).

## What the GPU chip shows

| Chip | `State` | Meaning |
|---|---|---|
| `—` | (helper not running) | The helper is missing or restarting |
| `asleep` | `asleep` | The dGPU is suspended; it was not woken to read it |
| `12%` (and a VRAM chip) | `active` | The dGPU is awake; figures are at most 15 s old |
| `—`, tooltip "GPU awake, no reading available" | `unavailable` | Awake, but NVML gave no reading |
| `—`, tooltip "No NVIDIA GPU" | `none` | No NVIDIA display device |

## How it reads

Every 3 s it reads `vendor`, `class` and `power/runtime_status` of the PCI devices in
`/sys/bus/pci/devices`; sysfs reads never resume a device. Only while the NVIDIA display device
is `active` does it open NVML (`libnvidia-ml.so.1`, loaded at run time), read utilisation and
VRAM, and shut NVML down again, and never more than once per 15 s: each NVML call restarts the
driver's idle timer, and with a read every 3 s the dGPU never suspended again once woken
(measured 2026-11-30, OS-187). Between NVML calls it republishes the last figures.

## D-Bus interface

Bus name `org.zeroos.GpuStatus1` on the session bus, object `/org/zeroos/GpuStatus`. All
properties are read-only and emit `org.freedesktop.DBus.Properties.PropertiesChanged` when they
change. Any session client may read them.

```xml
<interface name="org.zeroos.GpuStatus1">
  <!-- `none`, `asleep`, `unavailable` or `active`. -->
  <property name="State" type="s" access="read"/>
  <!-- GPU utilisation, 0 to 100; 0 unless `State` is `active`. -->
  <property name="UtilizationPercent" type="u" access="read"/>
  <!-- Total VRAM in MiB; 0 unless `State` is `active`. -->
  <property name="VramTotalMiB" type="u" access="read"/>
  <!-- Used VRAM in MiB; 0 unless `State` is `active`. -->
  <property name="VramUsedMiB" type="u" access="read"/>
</interface>
```

The binary takes no options. It exits 1 on a bus error: when its session bus goes away (it pings
the bus daemon on every 3 s tick) or when the name is already owned. systemd stops it with SIGTERM.

## Running it

In the image, `data/org.zeroos.GpuStatus1.service` lets D-Bus start it through the user unit
`data/zeroos-gpu-status.service` the first time the status bar reads it; the unit's sandbox
(no network, read-only system, home folders hidden behind a tmpfs with only the bus socket bound
in, 32 MB) passed V-SH16. `install.sh` installs both files only when `SYSTEMD_USER_DIR` is set,
because a unit that hides the home folders cannot start a binary from one; in development the
binary is installed alone and started by hand or by the tests.

## Development

The toolchain is pinned in `rust-toolchain.toml` (the same as ZeroAI's). From the repository root,
inside the `zeroos-dev` box:

```bash
just helpers          # rustfmt, clippy -D warnings, tests, doc gate, cargo-deny licences
just build-helpers    # release build, then ./install.sh picks it up
TESTS=gpu-chip dev/smoke.sh   # nested Plasma session: the chip with and without the helper
```

By hand, on a laptop with the dGPU:

```bash
helpers/zeroos-gpu-status/target/release/zeroos-gpu-status &
busctl --user get-property org.zeroos.GpuStatus1 /org/zeroos/GpuStatus org.zeroos.GpuStatus1 State
```

Dependencies (V-SH15): `zbus` 5 (MIT) and `nvml-wrapper` 0.13 (MIT OR Apache-2.0);
`libnvidia-ml` belongs to the NVIDIA userspace driver, a named exception of the design's licence
file. Licence: Apache-2.0.
