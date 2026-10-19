#!/bin/sh
set -eu
: "${commonHelpers:?}"
# shellcheck source=/dev/null
. "$commonHelpers"

# The battery half reads sysfs and needs no daemon. The stub busctl is present
# but refuses every call, so the profile half must stay unavailable. The helper
# streams forever, so the first sample comes from a background process, as the
# hardware check reads its own.
mkdir -p "$TMPDIR/power-sys/class/power_supply/BAT0" "$TMPDIR/power-bin"
printf 'Battery\n' > "$TMPDIR/power-sys/class/power_supply/BAT0/type"
printf 'Discharging\n' > "$TMPDIR/power-sys/class/power_supply/BAT0/status"
printf '42\n' > "$TMPDIR/power-sys/class/power_supply/BAT0/capacity"
printf '21000000\n' > "$TMPDIR/power-sys/class/power_supply/BAT0/energy_now"
printf '50000000\n' > "$TMPDIR/power-sys/class/power_supply/BAT0/energy_full"
printf '10000000\n' > "$TMPDIR/power-sys/class/power_supply/BAT0/power_now"
cat > "$TMPDIR/power-bin/busctl" <<'SH'
#!/bin/sh
exit 1
SH
chmod +x "$TMPDIR/power-bin/busctl"

# Start the stream against a sysfs root and a busctl stub, keep its first
# sample, and stop it. A missing sysfs root is a machine with no battery.
capture_power() {
    : > "$3"
    SHELL_POWER_SYS_ROOT="$1" \
        SHELL_POWER_BUSCTL="$2" \
        SHELL_POWER_INTERVAL=10 \
        shell-power-status > "$3" 2>/dev/null &
    power_pid=$!
    wait_until has_lines "$3" 1
    kill "$power_pid" >/dev/null 2>&1 || true
    wait "$power_pid" >/dev/null 2>&1 || true
}

capture_power "$TMPDIR/power-sys" "$TMPDIR/power-bin/busctl" "$TMPDIR/power-battery"
sed -n '1p' "$TMPDIR/power-battery" |
    jq -e '
        .battery.present == true and .battery.percent == 42 and
        .battery.status == "discharging" and .battery.time_s == 7560 and
        .battery.warning == null and .battery.devices[0].name == "BAT0" and
        .profile.available == false
    ' >/dev/null

# A machine with no battery reports it as absent so the bar hides the cell.
capture_power "$TMPDIR/power-empty-sys" "$TMPDIR/power-bin/busctl" "$TMPDIR/power-none"
sed -n '1p' "$TMPDIR/power-none" |
    jq -e '.battery.present == false and .battery.percent == null' >/dev/null

# UPower refines the percent, time, and warning level when it answers, and the
# daemon supplies the active profile and its degraded flag.
cat > "$TMPDIR/power-bin/busctl" <<'SH'
#!/bin/sh
set -eu
case "$1 $2 $6" in
    '--system get-property ActiveProfile') printf 's "performance"\n' ;;
    '--system get-property PerformanceInhibited') printf 's ""\n' ;;
    '--system get-property PerformanceDegraded') printf 's "battery"\n' ;;
    '--system get-property Percentage') printf 'd 37.0\nt 5400\nt 0\nu 3\n' ;;
    '--system set-property '*) printf '%s\n' "$*" >> "$SHELL_POWER_LOG" ;;
    *) exit 1 ;;
esac
SH
chmod +x "$TMPDIR/power-bin/busctl"
capture_power "$TMPDIR/power-sys" "$TMPDIR/power-bin/busctl" "$TMPDIR/power-refined"
sed -n '1p' "$TMPDIR/power-refined" |
    jq -e '
        .battery.percent == 37 and .battery.time_s == 5400 and .battery.warning == 3 and
        .profile.available == true and .profile.active == "performance" and
        .profile.inhibited == false and .profile.degraded == true
    ' >/dev/null

# The set subcommand writes the daemon property through busctl and rejects a
# profile outside the three the bar offers.
export SHELL_POWER_LOG="$TMPDIR/power-calls"
: > "$SHELL_POWER_LOG"
SHELL_POWER_BUSCTL="$TMPDIR/power-bin/busctl" shell-power-status set power-saver
test "$(cat "$SHELL_POWER_LOG")" = '--system set-property net.hadess.PowerProfiles /net/hadess/PowerProfiles net.hadess.PowerProfiles ActiveProfile s power-saver'
if SHELL_POWER_BUSCTL="$TMPDIR/power-bin/busctl" shell-power-status set turbo >/dev/null 2>&1; then
    echo 'shell-power-status accepted an unknown profile' >&2
    exit 1
fi
