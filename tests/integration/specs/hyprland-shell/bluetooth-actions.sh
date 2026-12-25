#!/bin/sh
set -eu
: "${commonHelpers:?}"
# shellcheck source=/dev/null
. "$commonHelpers"

mkdir -p "$TMPDIR/bluetooth-devices-bin" "$TMPDIR/bluetooth-devices-state"

# Broadcasting turns discoverability and pairing on together, marks the state,
# and turns both off again on request.
mkdir -p "$TMPDIR/bluetooth-broadcast-bin"
cat > "$TMPDIR/bluetooth-broadcast-bin/bluetoothctl" <<'SH'
#!/bin/sh
set -eu
printf '%s\n' "$*" >> "$SHELL_BLUETOOTH_BROADCAST_LOG"
SH
chmod +x "$TMPDIR/bluetooth-broadcast-bin/bluetoothctl"
export SHELL_BLUETOOTH_BROADCAST_LOG="$TMPDIR/bluetooth-broadcast-actions"
broadcast_state="$TMPDIR/bluetooth-broadcast-state"
rm -rf "$broadcast_state"
: > "$SHELL_BLUETOOTH_BROADCAST_LOG"
SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-broadcast-bin/bluetoothctl" \
    SHELL_BLUETOOTH_STATE_ROOT="$broadcast_state" \
    SHELL_BLUETOOTH_BROADCAST_SECONDS=600 \
    shell-bluetooth broadcast on
test "$(cat "$SHELL_BLUETOOTH_BROADCAST_LOG")" = 'discoverable on
pairable on'
test -e "$broadcast_state/broadcasting"
: > "$SHELL_BLUETOOTH_BROADCAST_LOG"
SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-broadcast-bin/bluetoothctl" \
    SHELL_BLUETOOTH_STATE_ROOT="$broadcast_state" \
    shell-bluetooth broadcast off
test "$(cat "$SHELL_BLUETOOTH_BROADCAST_LOG")" = 'discoverable off
pairable off'
test ! -e "$broadcast_state/broadcasting"
# The detached watchdog restores the adapter when the close path never runs.
: > "$SHELL_BLUETOOTH_BROADCAST_LOG"
SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-broadcast-bin/bluetoothctl" \
    SHELL_BLUETOOTH_STATE_ROOT="$broadcast_state" \
    SHELL_BLUETOOTH_BROADCAST_SECONDS=1 \
    shell-bluetooth broadcast on
wait_until grep -Fxq 'pairable off' "$SHELL_BLUETOOTH_BROADCAST_LOG"
test ! -e "$broadcast_state/broadcasting"

# The full list is a Rofi menu; the chosen row comes back as an index, so the
# action targets the same numbered entry the inline rows use. The menu carries
# devices only, in the popup's order: paired and online, paired and offline,
# then discovered.
cat > "$TMPDIR/bluetooth-devices-bin/rofi" <<'SH'
#!/bin/sh
set -eu
cat > /dev/null
printf '%s\n' "${SHELL_BLUETOOTH_PROMPT:-}"
SH
chmod +x "$TMPDIR/bluetooth-devices-bin/rofi"
cat > "$TMPDIR/bluetooth-devices-bin/desktop-theme" <<'SH'
#!/bin/sh
set -eu
printf '%s\n' "${SHELL_BLUETOOTH_THEME_MODE:-dark}"
SH
chmod +x "$TMPDIR/bluetooth-devices-bin/desktop-theme"
cat > "$TMPDIR/bluetooth-devices-bin/monitor-topology" <<'SH'
#!/bin/sh
set -eu
printf '%s\n' 'DP-1'
SH
chmod +x "$TMPDIR/bluetooth-devices-bin/monitor-topology"
cat > "$TMPDIR/bluetooth-devices-bin/bluetoothctl-action" <<'SH'
#!/bin/sh
set -eu
case "$*" in
    '') while IFS= read -r line; do
            case $line in
                'agent KeyboardDisplay') printf 'Agent registered\n' ;;
                default-agent) printf 'Default agent request successful\n' ;;
                pair\ *) printf '%s\n' "$line" >> "$SHELL_BLUETOOTH_LOG"; printf 'Pairing successful\n' ;;
                quit) exit 0 ;;
            esac
        done ;;
    devices) printf '%s\n' 'Device AA:BB:CC:DD:EE:01 Headset' 'Device AA:BB:CC:DD:EE:02 Mouse' 'Device AA:BB:CC:DD:EE:03 Keyboard' ;;
    'info AA:BB:CC:DD:EE:01') printf 'Name: Headset\nPaired: yes\nConnected: yes\nRSSI: -40\nIcon: audio-headset\n' ;;
    'info AA:BB:CC:DD:EE:02') printf 'Name: Mouse\nPaired: no\nConnected: no\nRSSI: -70\n' ;;
    'info AA:BB:CC:DD:EE:03') printf 'Name: Keyboard\nPaired: yes\nConnected: no\nIcon: input-keyboard\n' ;;
    *) printf '%s\n' "$*" >> "$SHELL_BLUETOOTH_LOG" ;;
  esac
SH
chmod +x "$TMPDIR/bluetooth-devices-bin/bluetoothctl-action"
export SHELL_BLUETOOTH_LOG="$TMPDIR/bluetooth-actions"
run_bluetooth_menu() {
    SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-devices-bin/bluetoothctl-action" \
        SHELL_BLUETOOTH_DESKTOP_THEME="$TMPDIR/bluetooth-devices-bin/desktop-theme" \
        SHELL_BLUETOOTH_MONITOR_TOPOLOGY="$TMPDIR/bluetooth-devices-bin/monitor-topology" \
        SHELL_BLUETOOTH_ROFI="$TMPDIR/bluetooth-devices-bin/rofi" \
        SHELL_BLUETOOTH_STATE_ROOT="$TMPDIR/bluetooth-devices-state" \
        SHELL_BLUETOOTH_PROMPT="$1" \
        shell-bluetooth menu
}
: > "$SHELL_BLUETOOTH_LOG"
run_bluetooth_menu 0
test "$(cat "$SHELL_BLUETOOTH_LOG")" = 'disconnect AA:BB:CC:DD:EE:01'
: > "$SHELL_BLUETOOTH_LOG"
run_bluetooth_menu 1
test "$(cat "$SHELL_BLUETOOTH_LOG")" = 'connect AA:BB:CC:DD:EE:03'
: > "$SHELL_BLUETOOTH_LOG"
run_bluetooth_menu 2
test "$(cat "$SHELL_BLUETOOTH_LOG")" = 'pair AA:BB:CC:DD:EE:02
trust AA:BB:CC:DD:EE:02
connect AA:BB:CC:DD:EE:02'

# Pairing a keyboard needs a registered agent to confirm the passkey, and
# bluetoothctl registers one only in an interactive session. The pair action
# trusts the device as well, which is how the keyboard keeps its bond when it
# reconnects itself.
mkdir -p "$TMPDIR/bluetooth-pair-bin"
cat > "$TMPDIR/bluetooth-pair-bin/bluetoothctl" <<'SH'
#!/bin/sh
set -eu
log=${SHELL_BLUETOOTH_PAIR_LOG:?}
agent=${SHELL_BLUETOOTH_PAIR_AGENT:?}
if [ "$#" -eq 0 ]; then
    while IFS= read -r line; do
        case $line in
            'agent KeyboardDisplay')
                printf 'Agent registered\n'
                : > "$agent"
                ;;
            default-agent) printf 'Default agent request successful\n' ;;
            pair\ *)
                if [ -e "$agent" ]; then
                    printf 'Confirm passkey 123456 (yes/no): '
                    read -r answer || answer=
                    if [ "$answer" = yes ]; then
                        printf 'Pairing successful\n'
                    else
                        printf 'Failed to pair: org.bluez.Error.AuthenticationFailed\n'
                    fi
                else
                    printf 'Failed to pair: org.bluez.Error.AuthenticationFailed\n'
                fi
                ;;
            quit) exit 0 ;;
        esac
    done
    exit 0
fi
printf '%s\n' "$*" >> "$log"
case $1 in
    pair)
        if [ -e "$agent" ]; then
            printf 'Pairing successful\n'
        else
            printf 'Failed to pair: org.bluez.Error.AuthenticationFailed\n'
            exit 1
        fi
        ;;
esac
SH
chmod +x "$TMPDIR/bluetooth-pair-bin/bluetoothctl"
pair_log="$TMPDIR/bluetooth-pair-actions"
pair_agent="$TMPDIR/bluetooth-pair-agent"
: > "$pair_log"
rm -f "$pair_agent"
SHELL_BLUETOOTHCTL="$TMPDIR/bluetooth-pair-bin/bluetoothctl" \
    SHELL_BLUETOOTH_STATE_ROOT="$TMPDIR/bluetooth-pair-state" \
    SHELL_BLUETOOTH_PAIR_LOG="$pair_log" \
    SHELL_BLUETOOTH_PAIR_AGENT="$pair_agent" \
    shell-bluetooth pair AA:BB:CC:DD:EE:01
printf 'trust AA:BB:CC:DD:EE:01\nconnect AA:BB:CC:DD:EE:01\n' > "$TMPDIR/expected-pair-actions"
cmp "$TMPDIR/expected-pair-actions" "$pair_log"
