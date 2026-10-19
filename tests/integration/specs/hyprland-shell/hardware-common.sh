#!/bin/sh
set -eu
: "${TMPDIR:?}"

mkdir -p "$TMPDIR/hardware-proc"
cat > "$TMPDIR/hardware-proc/meminfo" <<'EOF'
MemTotal:       32768000 kB
MemAvailable:   24576000 kB
MemFree:         1024000 kB
Cached:          2048000 kB
SReclaimable:     512000 kB
SwapTotal:       8388608 kB
SwapFree:        6291456 kB
EOF
printf '3661.90 1200.00\n' > "$TMPDIR/hardware-proc/uptime"
printf '0.72 0.65 0.60 2/1024 42\n' > "$TMPDIR/hardware-proc/loadavg"
printf 'cpu  100 0 100 800 0 0 0 0 0 0\n' > "$TMPDIR/hardware-proc/stat"
mkdir -p \
    "$TMPDIR/hardware-sys/class/hwmon/hwmon0" \
    "$TMPDIR/hardware-sys/class/hwmon/hwmon1" \
    "$TMPDIR/hardware-sys/class/hwmon/hwmon2" \
    "$TMPDIR/hardware-sys/devices/system/cpu/cpu0/cpufreq"
printf 'coretemp\n' > "$TMPDIR/hardware-sys/class/hwmon/hwmon0/name"
printf 'Package id 0\n' > "$TMPDIR/hardware-sys/class/hwmon/hwmon0/temp1_label"
printf '48000\n' > "$TMPDIR/hardware-sys/class/hwmon/hwmon0/temp1_input"
printf '65000000\n' > "$TMPDIR/hardware-sys/class/hwmon/hwmon0/power1_input"
printf 'nct6775\n' > "$TMPDIR/hardware-sys/class/hwmon/hwmon1/name"
printf 'CPU_FAN\n' > "$TMPDIR/hardware-sys/class/hwmon/hwmon1/fan1_label"
printf '1200\n' > "$TMPDIR/hardware-sys/class/hwmon/hwmon1/fan1_input"
printf 'AIO_PUMP\n' > "$TMPDIR/hardware-sys/class/hwmon/hwmon1/fan2_label"
printf '2100\n' > "$TMPDIR/hardware-sys/class/hwmon/hwmon1/fan2_input"
printf 'nvme\n' > "$TMPDIR/hardware-sys/class/hwmon/hwmon2/name"
printf '34000\n' > "$TMPDIR/hardware-sys/class/hwmon/hwmon2/temp1_input"
printf '3600000\n' > "$TMPDIR/hardware-sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq"
mkdir -p "$TMPDIR/hardware-bin"
cat > "$TMPDIR/hardware-bin/nvidia-smi" <<'SH'
#!/bin/sh
set -eu
printf '%s\n' "$*" >> "$SHELL_NVIDIA_LOG"
cat <<'EOF'
0, Disabled, 88, 1024, 8192, 70, 155.50
1, Enabled, 12, 900, 12288, 43, 35.25
EOF
SH
chmod +x "$TMPDIR/hardware-bin/nvidia-smi"
cat > "$TMPDIR/hardware-bin/liquidctl" <<'SH'
#!/bin/sh
set -eu
cat <<'EOF'
NZXT Kraken 2024 Elite RGB
Liquid temperature    33.8  C
Pump speed            2911  rpm
Pump duty              100  %
Fan speed              970  rpm
Fan duty                46  %
EOF
SH
chmod +x "$TMPDIR/hardware-bin/liquidctl"
cat > "$TMPDIR/hardware-bin/df" <<'SH'
#!/bin/sh
set -eu
cat <<'EOF'
Filesystem     Type      Size  Used Use% Mounted on
/dev/nvme0n1p2 ext4      1.8T   42G   3% /
/dev/sda1      ext4      500G  100G  20% /mnt/data
efivarfs       efivarfs  128K   76K  62% /sys/firmware/efi/efivars
tmpfs          tmpfs      16G     1M   1% /run
none           tmpfs     1.0M      0   0% /run/credentials/systemd-resolved.service
EOF
SH
chmod +x "$TMPDIR/hardware-bin/df"
export SHELL_NVIDIA_LOG="$TMPDIR/nvidia-queries"
