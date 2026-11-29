#!/bin/sh
# Report the NVIDIA dGPU's state without waking it (OS-40).
# Output, one line:  none | asleep | unavailable | active <util %> <used MiB> <total MiB>
# runtime_status is read from sysfs, which never resumes the device; nvidia-smi runs only when
# the device is already active, because NVML would wake it from D3cold.
for dev in /sys/bus/pci/devices/*; do
  [ "$(cat "$dev/vendor" 2>/dev/null)" = "0x10de" ] || continue
  case "$(cat "$dev/class" 2>/dev/null)" in 0x03*) ;; *) continue ;; esac
  status=$(cat "$dev/power/runtime_status" 2>/dev/null)
  if [ "$status" != "active" ]; then
    echo asleep
    exit 0
  fi
  if command -v nvidia-smi >/dev/null 2>&1 &&
     line=$(nvidia-smi --query-gpu=utilization.gpu,memory.used,memory.total \
            --format=csv,noheader,nounits 2>/dev/null | head -n 1) && [ -n "$line" ]; then
    echo "active $(echo "$line" | tr -d ' ' | tr ',' ' ')"
  else
    echo unavailable
  fi
  exit 0
done
echo none
