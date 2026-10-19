#!/bin/sh
set -eu
: "${commonHelpers:?}"
# shellcheck source=/dev/null
. "$commonHelpers"

# Nearby devices are grouped by pairing state and each group is sorted by
# name; an unpaired device is discovered even while it is connected. A device
# that reports no name is left out: its address is the only label it has, and
# that does not distinguish it from any other anonymous radio. BlueZ fills the
# alias with the address in that case, so the address shape counts as unnamed.
# A paired device is kept and sorted last even without a name. The list is
# polled only through the devices subcommand.
mkdir -p "$TMPDIR/bluetooth-devices-bin" "$TMPDIR/bluetooth-devices-state"
cat > "$TMPDIR/bluetooth-devices-bin/bluetoothctl" <<'SH'
#!/bin/sh
set -eu
case "$*" in
    devices)
        [ -z "${SCAN_TEST_CALLS:-}" ] || printf 'devices\n' >> "$SCAN_TEST_CALLS"
        printf '%s\n' 'Device AA:BB:CC:DD:EE:01 Headset' 'Device AA:BB:CC:DD:EE:02 Mouse' 'Device AA:BB:CC:DD:EE:03 Keyboard' 'Device AA:BB:CC:DD:EE:04 Speaker' 'Device AA:BB:CC:DD:EE:05' 'Device AA:BB:CC:DD:EE:06 aa:bb:cc:dd:ee:06' 'Device AA:BB:CC:DD:EE:07 00:11:22:33:44:55'
        ;;
    'info AA:BB:CC:DD:EE:01') printf 'Name: Headset\nPaired: yes\nConnected: yes\nRSSI: -40\nIcon: audio-headset\n' ;;
    'info AA:BB:CC:DD:EE:02') printf 'Name: Mouse\nPaired: no\nConnected: no\nRSSI: -70\n' ;;
    'info AA:BB:CC:DD:EE:03') printf 'Name: Keyboard\nPaired: yes\nConnected: no\nIcon: input-keyboard\n' ;;
    'info AA:BB:CC:DD:EE:04') printf 'Name: Speaker\nPaired: no\nConnected: yes\nRSSI: -55\n' ;;
    'info AA:BB:CC:DD:EE:05') printf 'Paired: no\nConnected: no\nRSSI: -80\n' ;;
    'info AA:BB:CC:DD:EE:06') printf 'Paired: no\nConnected: no\nRSSI: -80\n' ;;
    'info AA:BB:CC:DD:EE:07') printf 'Paired: yes\nConnected: no\nRSSI: -81\n' ;;
    *) exit 1 ;;
esac
SH
chmod +x "$TMPDIR/bluetooth-devices-bin/bluetoothctl"
SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-devices-bin/bluetoothctl" \
    SHELL_BLUETOOTH_STATE_ROOT="$TMPDIR/bluetooth-devices-state" \
    shell-bluetooth devices |
    jq -e '
        .scanning == false and (.devices | length) == 5 and
        (.paired_online | length) == 1 and .paired_online[0].address == "AA:BB:CC:DD:EE:01" and
        (.paired_offline | length) == 2 and .paired_offline[0].name == "Keyboard" and
        .paired_offline[1].name == "AA:BB:CC:DD:EE:07" and
        (.discovered | length) == 2 and .discovered[0].name == "Mouse" and
        .discovered[1].name == "Speaker" and .discovered[1].connected == true and
        .discovered[1].paired == false and (.discovered_top | length) == 2 and
        (.devices | map(.name) | index("AA:BB:CC:DD:EE:05")) == null and
        (.devices | map(.name) | index("aa:bb:cc:dd:ee:06")) == null and
        .devices[0].name == "Headset" and .devices[0].rssi == -40
    ' >/dev/null
# bluetoothctl masks RSSI into hex with the signed value in parentheses. The
# row must read the decimal; a value jq rejects aborts the whole list.
mkdir -p "$TMPDIR/bluetooth-rssi-bin"
cat > "$TMPDIR/bluetooth-rssi-bin/bluetoothctl" <<'SH'
#!/bin/sh
set -eu
case "$*" in
    devices) printf '%s\n' 'Device AA:BB:CC:DD:EE:01 Hex' 'Device AA:BB:CC:DD:EE:02 Plain' ;;
    'info AA:BB:CC:DD:EE:01') printf 'Name: Hex\n\tRSSI: 0xffffffad (-83)\n' ;;
    'info AA:BB:CC:DD:EE:02') printf 'Name: Plain\n\tRSSI: -70\n' ;;
    *) exit 1 ;;
esac
SH
chmod +x "$TMPDIR/bluetooth-rssi-bin/bluetoothctl"
SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-rssi-bin/bluetoothctl" \
    SHELL_BLUETOOTH_STATE_ROOT="$TMPDIR/bluetooth-rssi-state" \
    shell-bluetooth devices |
    jq -e '.devices[0].name == "Hex" and .devices[0].rssi == -83 and .devices[1].rssi == -70' >/dev/null
# A scan marks itself in flight until it finishes.
: > "$TMPDIR/bluetooth-devices-state/scanning"
SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-devices-bin/bluetoothctl" \
    SHELL_BLUETOOTH_STATE_ROOT="$TMPDIR/bluetooth-devices-state" \
    shell-bluetooth devices |
    jq -e '.scanning == true' >/dev/null
rm -f "$TMPDIR/bluetooth-devices-state/scanning"

# The watch helper does no list work while nothing is scanning, and emits the
# list once, with scanning cleared, for a scan that has finished.
test "$(
    SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-devices-bin/bluetoothctl" \
        SHELL_BLUETOOTH_STATE_ROOT="$TMPDIR/bluetooth-devices-state" \
        timeout 3 shell-bluetooth watch 2>/dev/null | wc -l
)" -eq 0
SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-devices-bin/bluetoothctl" \
    SHELL_BLUETOOTH_STATE_ROOT="$TMPDIR/bluetooth-devices-state" \
    check_scan_watch "$TMPDIR/bluetooth-devices-state" shell-bluetooth

# bluetoothctl starts discovery and returns at once unless it is given
# --timeout, and discovery stops when it exits. The scan must pass the timeout
# to the tool rather than wrap it in coreutils timeout, or the scan marker is
# gone before the watcher's tick and the list never refreshes.
cat > "$TMPDIR/bluetooth-devices-bin/scan" <<'SH'
#!/bin/sh
set -eu
printf '%s\n' "$*" >> "$SHELL_BLUETOOTH_SCAN_LOG"
case $1 in
    --timeout) while [ ! -e "$SHELL_BLUETOOTH_SCAN_RELEASE" ]; do sleep 0.1; done ;;
esac
SH
chmod +x "$TMPDIR/bluetooth-devices-bin/scan"
export SHELL_BLUETOOTH_SCAN_LOG="$TMPDIR/bluetooth-scan-args"
export SHELL_BLUETOOTH_SCAN_RELEASE="$TMPDIR/bluetooth-scan-release"
: > "$SHELL_BLUETOOTH_SCAN_LOG"
rm -rf "$TMPDIR/bluetooth-scan-state"
SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-devices-bin/scan" \
    SHELL_BLUETOOTH_SCAN_SECONDS=2 \
    SHELL_BLUETOOTH_STATE_ROOT="$TMPDIR/bluetooth-scan-state" \
    shell-bluetooth scan
wait_until has_lines "$SHELL_BLUETOOTH_SCAN_LOG" 1
test "$(cat "$SHELL_BLUETOOTH_SCAN_LOG")" = '--timeout 2 scan on'
test -e "$TMPDIR/bluetooth-scan-state/scanning"
: > "$SHELL_BLUETOOTH_SCAN_RELEASE"
wait_until test ! -e "$TMPDIR/bluetooth-scan-state/scanning"
