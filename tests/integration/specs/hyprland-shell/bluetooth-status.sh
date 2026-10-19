#!/bin/sh
set -eu
: "${commonHelpers:?}"
# shellcheck source=/dev/null
. "$commonHelpers"

mkdir -p "$TMPDIR/bluetooth-bin"
cat > "$TMPDIR/bluetooth-bin/bluetoothctl" <<'SH'
#!/bin/sh
exec sleep 600
SH
chmod +x "$TMPDIR/bluetooth-bin/bluetoothctl"
SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-bin/bluetoothctl" \
    timeout 30 shell-bluetooth status |
    jq -e '.available == false and .powered == false and .adapter == ""' >/dev/null

# A powered adapter with a headset attached: connected and audio are
# separate states because they are drawn with separate glyphs.
mkdir -p "$TMPDIR/bluetooth-sys/class/bluetooth/hci0"
cat > "$TMPDIR/bluetooth-bin/bluetoothctl-powered" <<'SH'
#!/bin/sh
set -eu
case "$*" in
    show) printf 'Powered: yes\n' ;;
    'devices Connected') printf '%s' "${SHELL_BLUETOOTH_DEVICES-Device AA:BB:CC:DD:EE:FF Headset}" ;;
    'info AA:BB:CC:DD:EE:FF') printf 'Icon: %s\n' "${SHELL_BLUETOOTH_ICON:-audio-headset}" ;;
    *) exit 1 ;;
esac
SH
chmod +x "$TMPDIR/bluetooth-bin/bluetoothctl-powered"
SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-bin/bluetoothctl-powered" \
    SHELL_BLUETOOTH_SYS_ROOT="$TMPDIR/bluetooth-sys" \
    shell-bluetooth status |
    jq -e '.available == true and .powered == true and .connected == true and .audio == true and .adapter == "hci0"' >/dev/null
# A stopped service is not a usable control, even when the kernel exposes an
# adapter: the bar hides it instead of offering a toggle that cannot act.
SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-bin/bluetoothctl" \
    SHELL_BLUETOOTH_SYS_ROOT="$TMPDIR/bluetooth-sys" \
    shell-bluetooth status |
    jq -e '.available == false and .powered == false and .adapter == "hci0"' >/dev/null
SHELL_BLUETOOTH_ICON=input-mouse \
    SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-bin/bluetoothctl-powered" \
    SHELL_BLUETOOTH_SYS_ROOT="$TMPDIR/bluetooth-sys" \
    shell-bluetooth status |
    jq -e '.connected == true and .audio == false' >/dev/null
SHELL_BLUETOOTH_DEVICES='' \
    SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-bin/bluetoothctl-powered" \
    SHELL_BLUETOOTH_SYS_ROOT="$TMPDIR/bluetooth-sys" \
    shell-bluetooth status |
    jq -e '.powered == true and .connected == false and .audio == false' >/dev/null

# BlueZ's AutoEnable policy powers the adapter on at every boot, so the toggle
# records the choice and the session start replays it.
cat > "$TMPDIR/bluetooth-bin/bluetoothctl-toggle" <<'SH'
#!/bin/sh
set -eu
printf '%s\n' "$*" >> "$SHELL_BLUETOOTH_LOG"
case "$*" in
    show) printf '%s\n' 'Powered: yes' ;;
    'power off') ;;
    'power on') ;;
    *) exit 1 ;;
esac
SH
chmod +x "$TMPDIR/bluetooth-bin/bluetoothctl-toggle"
export SHELL_BLUETOOTH_LOG="$TMPDIR/bluetooth-power-actions"
: > "$SHELL_BLUETOOTH_LOG"
bluetooth_toggle() {
    SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-bin/bluetoothctl-toggle" \
        SHELL_BLUETOOTH_STATE_HOME="$TMPDIR/bluetooth-user-state" \
        SHELL_BLUETOOTH_SYS_ROOT="$TMPDIR/bluetooth-sys" \
        "$@"
}
bluetooth_toggle shell-bluetooth toggle
bluetooth_power_file=$TMPDIR/bluetooth-user-state/mineugene-desktop/bluetooth-power
test "$(cat "$bluetooth_power_file")" = off
: > "$SHELL_BLUETOOTH_LOG"
bluetooth_toggle shell-bluetooth restore
test "$(cat "$SHELL_BLUETOOTH_LOG")" = 'power off'
printf 'on\n' > "$bluetooth_power_file"
: > "$SHELL_BLUETOOTH_LOG"
bluetooth_toggle shell-bluetooth restore
test "$(cat "$SHELL_BLUETOOTH_LOG")" = 'power on'
rm -f "$bluetooth_power_file"
: > "$SHELL_BLUETOOTH_LOG"
bluetooth_toggle shell-bluetooth restore
test ! -s "$SHELL_BLUETOOTH_LOG"
# A radio the daemon never answers for is not a failed unit on every login.
cat > "$TMPDIR/bluetooth-bin/bluetoothctl-denied" <<'SH'
#!/bin/sh
exit 1
SH
chmod +x "$TMPDIR/bluetooth-bin/bluetoothctl-denied"
printf 'on\n' > "$bluetooth_power_file"
if ! RADIO_POWER_RESTORE_TRIES=1 \
    SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-bin/bluetoothctl-denied" \
    SHELL_BLUETOOTH_STATE_HOME="$TMPDIR/bluetooth-user-state" \
    SHELL_BLUETOOTH_SYS_ROOT="$TMPDIR/bluetooth-sys" \
    shell-bluetooth restore 2>/dev/null; then
    echo 'shell-bluetooth restore failed on an unreachable adapter' >&2
    exit 1
fi
