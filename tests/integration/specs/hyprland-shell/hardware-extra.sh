#!/bin/sh
set -eu
: "${hardwareStatusCommand:?}"
: "${commonHelpers:?}"
: "${hardwareCommon:?}"
# shellcheck source=/dev/null
. "$commonHelpers"
# shellcheck source=/dev/null
. "$hardwareCommon"

mkdir -p "$TMPDIR/missing-proc" "$TMPDIR/missing-sys" "$TMPDIR/missing-bin"
cp "$TMPDIR/hardware-proc/meminfo" "$TMPDIR/missing-proc/meminfo"
cp "$TMPDIR/hardware-proc/loadavg" "$TMPDIR/missing-proc/loadavg"
cp "$TMPDIR/hardware-proc/uptime" "$TMPDIR/missing-proc/uptime"
printf 'cpu  100 0 100 800 0 0 0 0 0 0\n' > "$TMPDIR/missing-proc/stat"
PATH="$TMPDIR/missing-bin" \
    SHELL_HARDWARE_INTERVAL=1 \
    SHELL_HARDWARE_DF=true \
    SHELL_HARDWARE_PROC_ROOT="$TMPDIR/missing-proc" \
    SHELL_HARDWARE_SYS_ROOT="$TMPDIR/missing-sys" \
    "$hardwareStatusCommand" > "$TMPDIR/missing-status" &
missing_hardware_pid=$!
wait_until test -s "$TMPDIR/missing-status"
kill "$missing_hardware_pid" >/dev/null 2>&1 || true
wait "$missing_hardware_pid" >/dev/null 2>&1 || true
missing_line=$(head -n 1 "$TMPDIR/missing-status")
printf '%s\n' "$missing_line" | jq -e '
    .cpu.temp_c == null and
    .cpu.frequency_mhz == null and
    .gpu.present == false and
    .gpu.usage == null and
    .cooling.available == false and
    (.storage.devices | length) == 0 and
    .storage.temp_c == null
' >/dev/null

# No fan labels in hwmon: the AIO pump and fan speeds come from liquidctl.
mkdir -p "$TMPDIR/liquidctl-sys/class/hwmon/hwmon0" \
    "$TMPDIR/liquidctl-sys/devices/system/cpu/cpu0/cpufreq"
printf 'coretemp\n' > "$TMPDIR/liquidctl-sys/class/hwmon/hwmon0/name"
printf 'Package id 0\n' > "$TMPDIR/liquidctl-sys/class/hwmon/hwmon0/temp1_label"
printf '48000\n' > "$TMPDIR/liquidctl-sys/class/hwmon/hwmon0/temp1_input"
printf '3600000\n' > "$TMPDIR/liquidctl-sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq"
PATH="$TMPDIR/missing-bin" \
    SHELL_HARDWARE_INTERVAL=1 \
    SHELL_HARDWARE_DF=true \
    SHELL_HARDWARE_LIQUIDCTL="$TMPDIR/hardware-bin/liquidctl" \
    SHELL_HARDWARE_PROC_ROOT="$TMPDIR/hardware-proc" \
    SHELL_HARDWARE_SYS_ROOT="$TMPDIR/liquidctl-sys" \
    "$hardwareStatusCommand" > "$TMPDIR/liquidctl-status" &
liquidctl_pid=$!
wait_until has_lines "$TMPDIR/liquidctl-status" 1
kill "$liquidctl_pid" >/dev/null 2>&1 || true
wait "$liquidctl_pid" >/dev/null 2>&1 || true
liquidctl_line=$(head -n 1 "$TMPDIR/liquidctl-status")
printf '%s\n' "$liquidctl_line" | jq -e '
    .cooling.available == true and
    .cooling.cpu_fan_rpm == 970 and
    .cooling.aio_pump_rpm == 2911
' >/dev/null

# An AMD GPU reads usage and VRAM from the DRM device behind its hwmon node;
# only temperature and power live on the hwmon node itself.
mkdir -p "$TMPDIR/amdgpu-sys/class/hwmon/hwmon0/device" \
    "$TMPDIR/amdgpu-sys/devices/system/cpu/cpu0/cpufreq"
printf 'amdgpu\n' > "$TMPDIR/amdgpu-sys/class/hwmon/hwmon0/name"
printf '37\n' > "$TMPDIR/amdgpu-sys/class/hwmon/hwmon0/device/gpu_busy_percent"
printf '%s\n' "$((2048 * 1048576))" > "$TMPDIR/amdgpu-sys/class/hwmon/hwmon0/device/mem_info_vram_used"
printf '%s\n' "$((8192 * 1048576))" > "$TMPDIR/amdgpu-sys/class/hwmon/hwmon0/device/mem_info_vram_total"
printf '41000\n' > "$TMPDIR/amdgpu-sys/class/hwmon/hwmon0/temp1_input"
printf '73000000\n' > "$TMPDIR/amdgpu-sys/class/hwmon/hwmon0/power1_input"
printf '2400000\n' > "$TMPDIR/amdgpu-sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq"
PATH="$TMPDIR/missing-bin" \
    SHELL_HARDWARE_INTERVAL=1 \
    SHELL_HARDWARE_DF=true \
    SHELL_HARDWARE_PROC_ROOT="$TMPDIR/hardware-proc" \
    SHELL_HARDWARE_SYS_ROOT="$TMPDIR/amdgpu-sys" \
    "$hardwareStatusCommand" > "$TMPDIR/amdgpu-status" &
amdgpu_pid=$!
wait_until has_lines "$TMPDIR/amdgpu-status" 1
kill "$amdgpu_pid" >/dev/null 2>&1 || true
wait "$amdgpu_pid" >/dev/null 2>&1 || true
amdgpu_line=$(head -n 1 "$TMPDIR/amdgpu-status")
printf '%s\n' "$amdgpu_line" | jq -e '
    .gpu.present == true and
    .gpu.usage == 37 and
    .gpu.vram_used_mib == 2048 and
    .gpu.vram_total_mib == 8192 and
    .gpu.temp_c == 41 and
    .gpu.power_w == 73
' >/dev/null

# Host backends win over the generic scan, so a machine whose cooler cannot be
# named in hwmon and whose RAPL counter is unreadable can supply both readings.
cat > "$TMPDIR/hardware-bin/cooling-override" <<'SH'
#!/bin/sh
printf 'cpu_fan_rpm=1500\naio_pump_rpm=2800\n'
SH
chmod +x "$TMPDIR/hardware-bin/cooling-override"
cat > "$TMPDIR/hardware-bin/cpu-power-override" <<'SH'
#!/bin/sh
printf '42.5\n'
SH
chmod +x "$TMPDIR/hardware-bin/cpu-power-override"
PATH="$TMPDIR/missing-bin" \
    SHELL_HARDWARE_INTERVAL=1 \
    SHELL_HARDWARE_DF=true \
    SHELL_HARDWARE_COOLING_CMD="$TMPDIR/hardware-bin/cooling-override" \
    SHELL_HARDWARE_CPU_POWER_CMD="$TMPDIR/hardware-bin/cpu-power-override" \
    SHELL_HARDWARE_PROC_ROOT="$TMPDIR/hardware-proc" \
    SHELL_HARDWARE_SYS_ROOT="$TMPDIR/hardware-sys" \
    "$hardwareStatusCommand" > "$TMPDIR/override-status" &
override_pid=$!
wait_until has_lines "$TMPDIR/override-status" 1
kill "$override_pid" >/dev/null 2>&1 || true
wait "$override_pid" >/dev/null 2>&1 || true
override_line=$(head -n 1 "$TMPDIR/override-status")
printf '%s\n' "$override_line" | jq -e '
    .cooling.available == true and
    .cooling.cpu_fan_rpm == 1500 and
    .cooling.aio_pump_rpm == 2800 and
    .cpu.power_w == 42.5
' >/dev/null
