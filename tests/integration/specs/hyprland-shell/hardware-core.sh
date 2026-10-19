#!/bin/sh
set -eu
: "${hardwareStatusCommand:?}"
: "${commonHelpers:?}"
: "${hardwareCommon:?}"
# shellcheck source=/dev/null
. "$commonHelpers"
# shellcheck source=/dev/null
. "$hardwareCommon"

PATH="$TMPDIR/hardware-bin:$PATH" \
    SHELL_HARDWARE_INTERVAL=1 \
    SHELL_HARDWARE_DF="$TMPDIR/hardware-bin/df" \
    SHELL_HARDWARE_PROC_ROOT="$TMPDIR/hardware-proc" \
    SHELL_HARDWARE_SYS_ROOT="$TMPDIR/hardware-sys" \
    "$hardwareStatusCommand" > "$TMPDIR/hardware-status" &
hardware_pid=$!
wait_until has_lines "$TMPDIR/hardware-status" 1
# Advance the counters only once the first sample has read them, so the
# second sample is a known delta.
printf 'cpu  150 0 150 900 0 0 0 0 0 0\n' > "$TMPDIR/hardware-proc/stat"
wait_until has_lines "$TMPDIR/hardware-status" 2
kill "$hardware_pid" >/dev/null 2>&1 || true
wait "$hardware_pid" >/dev/null 2>&1 || true
hardware_line=$(sed -n '2p' "$TMPDIR/hardware-status")
printf '%s\n' "$hardware_line" | jq -e '
    .cpu.usage == 50 and
    .cpu.temp_c == 48 and
    .cpu.load1 == 0.72 and
    .cpu.load5 == 0.65 and
    .cpu.load15 == 0.60 and
    .cpu.frequency_mhz == 3600 and
    .cpu.frequency_max_mhz == 3600 and
    .cpu.power_w == 65 and
    .uptime_seconds == 3661
' >/dev/null
printf '%s\n' "$hardware_line" | jq -e '
    .memory.usage == 25 and
    .memory.used_gib == 7.81 and
    .memory.total_gib == 31.25 and
    .memory.cache_gib == 2.44 and
    .memory.available_gib == 23.44 and
    .memory.swap_used_gib == 2 and
    .memory.swap_total_gib == 8 and
    .memory.swap_usage == 25
' >/dev/null
printf '%s\n' "$hardware_line" | jq -e '
    .gpu.present == true and
    .gpu.index == 1 and
    .gpu.usage == 12 and
    .gpu.vram_used_mib == 900 and
    .gpu.vram_total_mib == 12288 and
    .gpu.temp_c == 43 and
    .gpu.power_w == 35.25
' >/dev/null
printf '%s\n' "$hardware_line" | jq -e '
    (.storage.devices | length) == 2 and
    .storage.devices[0].mount == "/" and
    .storage.devices[0].percent == 3 and
    .storage.devices[0].used == "42G" and
    .storage.devices[0].size == "1.8T" and
    .storage.devices[1].mount == "/mnt/data" and
    .storage.temp_c == 34 and
    .cooling.available == true and
    .cooling.cpu_fan_rpm == 1200 and
    .cooling.aio_pump_rpm == 2100
' >/dev/null
test "$(cat "$SHELL_NVIDIA_LOG")" = '--query-gpu=index,display_active,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw --format=csv,noheader,nounits
--query-gpu=index,display_active,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw --format=csv,noheader,nounits'
