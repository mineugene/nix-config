#!/bin/sh
set -eu

# shellcheck source=/dev/null
. "$SCAN_LIFECYCLE_LIB"
# shellcheck source=/dev/null
. "$THEMED_ROFI_LIB"
# shellcheck source=/dev/null
. "$RADIO_POWER_LIB"

bluetoothctl=${SHELL_BLUETOOTHCTL:-bluetoothctl}
sys_root=${SHELL_BLUETOOTH_SYS_ROOT:-/sys}
state_root=${SHELL_BLUETOOTH_STATE_ROOT:-${XDG_RUNTIME_DIR:-/tmp}/shell-bluetooth}
state_home=${SHELL_BLUETOOTH_STATE_HOME:-${XDG_STATE_HOME:-${HOME:?HOME must be set}/.local/state}}
power_state_file=$state_home/mineugene-desktop/bluetooth-power
scan_seconds=${SHELL_BLUETOOTH_SCAN_SECONDS:-8}
rofi=${SHELL_BLUETOOTH_ROFI:-rofi}
desktop_theme=${SHELL_BLUETOOTH_DESKTOP_THEME:-desktop-theme}
monitor_topology=${SHELL_BLUETOOTH_MONITOR_TOPOLOGY:-monitor-topology}

# Capability is a property of the machine, so it is read from the adapters the
# kernel exposes. bluetoothctl reports no controller while the radio is blocked,
# which would otherwise hide the control exactly when it is needed to unblock it.
# The adapter name travels with the state so the bar can identify the link.
adapter_name() {
    for adapter in "$sys_root"/class/bluetooth/*; do
        [ -e "$adapter" ] || continue
        printf '%s\n' "${adapter##*/}"
        return 0
    done
    return 1
}

emit() {
    printf '{"available":%s,"powered":%s,"connected":%s,"audio":%s,"adapter":"%s"}\n' "$1" "$2" "$3" "$4" "$5"
}

# A connected headset is what the radio is usually for, so it is reported
# separately from a connected input device: the two deserve different glyphs.
connections() {
    connected=false
    audio=false

    devices=$(timeout 5 "$bluetoothctl" devices Connected 2>/dev/null || true)
    [ -n "$devices" ] || return 0
    connected=true

    # The loop is a pipeline stage, so it cannot assign to the caller: it
    # reports an audio device by exiting non-zero instead.
    printf '%s\n' "$devices" | while IFS=' ' read -r keyword address _; do
        [ "$keyword" = Device ] || continue
        info=$(timeout 5 "$bluetoothctl" info "$address" 2>/dev/null || true)
        case $info in
            *'Icon: audio-'*) exit 1 ;;
        esac
    done || audio=true

    return 0
}

status() {
    if ! adapter=$(adapter_name); then
        emit false false false false ""
        return
    fi

    # A stopped or missing Bluetooth service cannot be controlled from the
    # bar, so the control hides rather than offering a toggle that fails.
    if ! output=$(timeout 5 "$bluetoothctl" show 2>/dev/null); then
        emit false false false false "$adapter"
        return
    fi

    case $output in
        *'Powered: yes'*) ;;
        *)
            emit true false false false "$adapter"
            return
            ;;
    esac

    connections
    emit true true "$connected" "$audio" "$adapter"
}

# BlueZ fills a device's alias with its own address when the remote reports no
# name, so an address-shaped label is not a name a row can use.
address_like() {
    label=$(printf '%s' "$1" | tr -d ' :-')
    case $label in
        '' | *[!0-9A-Fa-f]*) return 1 ;;
    esac
    [ "${#label}" -eq 12 ]
}

# The fields a device row shows come from one `info` query per address. RSSI is
# only present for a device seen in a recent scan, so it is optional and a
# missing value sorts last. `devices` lists the cached alias next to the
# address, which covers a paired device that is not currently answering.
device_json() {
    address=$1
    listed_name=${2-}
    info=$(timeout 5 "$bluetoothctl" info "$address" 2>/dev/null || true)

    name=$(printf '%s\n' "$info" | sed -n 's/^[[:space:]]*Name: //p' | head -n 1)
    address_like "$name" && name=
    [ -n "$name" ] || name=$listed_name
    named=true
    if [ -z "$name" ] || address_like "$name"; then
        name=$address
        named=false
    fi

    paired=false
    case $info in *'Paired: yes'*) paired=true ;; esac
    connected=false
    case $info in *'Connected: yes'*) connected=true ;; esac
    audio=false
    case $info in *'Icon: audio-'*) audio=true ;; esac

    # bluetoothctl prints RSSI as a hex-masked value with a signed decimal in
    # parentheses ("0xffffffad (-83)"). Only the decimal is valid JSON, and a
    # value jq rejects aborts the whole list.
    rssi=null
    rssi_value=$(printf '%s\n' "$info" | sed -n 's/^[[:space:]]*RSSI: .*(\(-\{0,1\}[0-9]\{1,\}\)).*$/\1/p' | head -n 1)
    if [ -z "$rssi_value" ]; then
        rssi_value=$(printf '%s\n' "$info" | sed -n 's/^[[:space:]]*RSSI: \(-\{0,1\}[0-9]\{1,\}\)$/\1/p' | head -n 1)
    fi
    if [ -n "$rssi_value" ]; then
        rssi=$rssi_value
    fi

    jq -nc \
        --arg address "$address" \
        --arg name "$name" \
        --argjson named "$named" \
        --argjson paired "$paired" \
        --argjson connected "$connected" \
        --argjson audio "$audio" \
        --argjson rssi "$rssi" \
        '{address:$address,name:$name,named:$named,paired:$paired,connected:$connected,audio:$audio,rssi:$rssi}'
}

list_devices() {
    scanning=false
    if scan_active "$state_root"; then
        scanning=true
    fi

    rows=
    devices=$(timeout 5 "$bluetoothctl" devices 2>/dev/null || true)
    while IFS=' ' read -r keyword address rest; do
        [ "$keyword" = Device ] || continue
        [ -n "$address" ] || continue
        rows="$rows$(device_json "$address" "$rest")
"
    done <<EOF
$devices
EOF

    # An unnamed device offers nothing to recognise in a row and no name to
    # pair by, so it is left out of every list except when it is already
    # paired: then it is the user's own device and still worth reaching.
    printf '%s' "$rows" |
        jq -sc --argjson scanning "$scanning" \
            'sort_by([(if .named then 0 else 1 end), (.name | ascii_downcase)]) as $devices |
             ($devices | map(select(.named or .paired))) as $known |
             ($known | map(select(.paired and .connected))) as $online |
             ($known | map(select(.paired and (.connected | not)))) as $offline |
             ($known | map(select(.paired | not))) as $discovered |
             {scanning:$scanning,
              devices:$known,
              paired_online:$online,
              paired_offline:$offline,
              discovered:$discovered,
              discovered_top:($discovered[0:6])}'
}

# Broadcasting makes the adapter discoverable and pairable so a remote can find
# and pair with this machine. It lasts only while the popover is open, so the
# popup's own close path turns it off; the watchdog below is the backstop for
# when that path never runs, such as a shell or helper crash.
broadcast_marker=$state_root/broadcasting
broadcast_pid=$state_root/broadcast.pid
broadcast_seconds=${SHELL_BLUETOOTH_BROADCAST_SECONDS:-900}

broadcast_stop_watchdog() {
    [ -f "$broadcast_pid" ] || return 0
    pid=$(cat "$broadcast_pid" 2>/dev/null || true)
    if [ -n "$pid" ]; then
        kill "$pid" 2>/dev/null || true
    fi
    rm -f "$broadcast_pid"
}

broadcast_disable() {
    rm -f "$broadcast_marker"
    timeout 5 "$bluetoothctl" discoverable off >/dev/null 2>&1 || true
    timeout 5 "$bluetoothctl" pairable off >/dev/null 2>&1 || true
}

broadcast_watchdog() {
    sleep "$broadcast_seconds"
    broadcast_disable
    rm -f "$broadcast_pid"
}

broadcast_on() {
    mkdir -p "$state_root"
    broadcast_stop_watchdog
    timeout 5 "$bluetoothctl" discoverable on >/dev/null 2>&1 || true
    timeout 5 "$bluetoothctl" pairable on >/dev/null 2>&1 || true
    : > "$broadcast_marker"
    ( broadcast_watchdog ) >/dev/null 2>&1 &
    printf '%s\n' "$!" > "$broadcast_pid"
}

broadcast_off() {
    broadcast_stop_watchdog
    broadcast_disable
}

scan_devices() {
    scan_begin "$state_root"
    # The scan is detached and bounded. bluetoothctl starts discovery and
    # returns at once unless it is given --timeout, and discovery stops when it
    # exits, so the timeout is passed to bluetoothctl rather than wrapped
    # around it: otherwise the marker is gone before the watcher's tick sees it
    # and the list never refreshes.
    (
        "$bluetoothctl" --timeout "$scan_seconds" scan on >/dev/null 2>&1 || true
        scan_end "$state_root"
    ) >/dev/null 2>&1 &
    exit 0
}

set_power() {
    timeout 5 "$bluetoothctl" power "$1" || return 1
    radio_power_write "$power_state_file" "$1"
}

# The full list lives in a Rofi menu, the same surface as the Wi-Fi list and
# the power dialogs. Rofi reports the chosen row by index, so a device name
# never reaches a shell.
menu_devices() {
    resolve_rofi_theme menu "$desktop_theme" "$monitor_topology"

    devices=$(list_devices)
    entries=$(printf '%s' "$devices" | jq -c '
        def device_glyph: if .audio then "󰂰" else "󰂯" end;
        def device_status: if .connected then "Connected" elif .paired then "Paired" else "" end;
        def device_row: {display: "\(device_glyph)  \(.name)  \(device_status)" | sub(" +$"; ""), address: .address, paired: .paired, connected: .connected};
        (.paired_online + .paired_offline + .discovered) | map(device_row)
    ')
    lines=$(printf '%s' "$entries" | jq -r '.[].display')
    [ -n "$lines" ] || exit 0

    if ! choice=$(printf '%s\n' "$lines" | "$rofi" \
        -dmenu \
        -i \
        -p Bluetooth \
        -monitor "$ROFI_MONITOR" \
        -theme "$ROFI_THEME" \
        -no-custom \
        -no-cycle \
        -click-to-exit \
        -format i \
        -selected-row 0 \
        -hover-select \
        -me-select-entry '' \
        -me-accept-entry MousePrimary); then
        exit 0
    fi
    [ -n "$choice" ] || exit 0

    # Rofi has no disabled rows, so the list carries devices only: the order
    # still groups paired devices ahead of discovered ones, and the row itself
    # states the pairing.
    entry=$(printf '%s' "$entries" | jq -c --argjson index "$choice" '.[$index] // {}')
    address=$(printf '%s' "$entry" | jq -r '.address // ""')
    [ -n "$address" ] || exit 0
    connected=$(printf '%s' "$entry" | jq -r '.connected // false')
    paired=$(printf '%s' "$entry" | jq -r '.paired // false')
    if [ "$connected" = true ]; then
        device_action disconnect "$address"
    elif [ "$paired" = true ]; then
        device_action connect "$address"
    else
        device_action pair "$address"
    fi
}

# BlueZ needs a registered agent to confirm the passkey a keyboard shows, and
# bluetoothctl registers one only inside an interactive session. The row click
# is the user's consent, so the confirmation is answered automatically.
pair_device() {
    address=$1
    session=$state_root/pair
    mkdir -p "$session"
    rm -f "$session/in" "$session/log"
    mkfifo "$session/in"

    "$bluetoothctl" < "$session/in" > "$session/log" 2>&1 &
    agent_pid=$!
    exec 3> "$session/in"
    trap 'kill "$agent_pid" 2>/dev/null || true; exec 3>&-; rm -f "$session/in"' EXIT

    printf 'agent KeyboardDisplay\ndefault-agent\n' >&3 || true
    waits=0
    while ! grep -q 'Default agent request successful' "$session/log" 2>/dev/null; do
        waits=$((waits + 1))
        [ "$waits" -lt 50 ] || return 1
        sleep 0.1
    done

    printf 'pair %s\n' "$address" >&3 || true
    confirmed=false
    waits=0
    while ! grep -q 'Pairing successful' "$session/log" 2>/dev/null; do
        if grep -q 'Failed to pair' "$session/log" 2>/dev/null; then
            return 1
        fi
        if [ "$confirmed" = false ] && grep -qi 'yes/no' "$session/log" 2>/dev/null; then
            printf 'yes\n' >&3 || true
            confirmed=true
        fi
        waits=$((waits + 1))
        [ "$waits" -lt 300 ] || return 1
        sleep 0.1
    done

    printf 'quit\n' >&3 || true
    exec 3>&-
    wait "$agent_pid" 2>/dev/null || true
    rm -f "$session/in"
}

device_action() {
    action=$1
    address=$2
    case $address in
        '' | *[!0-9A-Fa-f:]*) exit 64 ;;
    esac
    case $action in
        pair | connect | disconnect | forget) ;;
        *) exit 64 ;;
    esac

    if [ "$action" = forget ]; then
        exec "$bluetoothctl" remove "$address"
    fi

    if [ "$action" = pair ]; then
        pair_device "$address" || exit 1
        # A bond alone is not enough for a device that reconnects itself: trust
        # lets BlueZ accept the keyboard's connection without another prompt.
        timeout 10 "$bluetoothctl" trust "$address" >/dev/null 2>&1 || true
        timeout 20 "$bluetoothctl" connect "$address" >/dev/null 2>&1 || true
        exit 0
    fi
    exec "$bluetoothctl" "$action" "$address"
}

case ${1-} in
    status)
        [ "$#" -eq 1 ] || exit 2
        status
        ;;
    toggle)
        [ "$#" -eq 1 ] || exit 2
        case $(status) in
            *'"powered":true'*) set_power off ;;
            *'"available":true'*) set_power on ;;
            *) exit 1 ;;
        esac
        ;;
    restore)
        [ "$#" -eq 1 ] || exit 2
        radio_power_restore "$power_state_file" set_power
        ;;
    devices)
        [ "$#" -eq 1 ] || exit 2
        list_devices
        ;;
    watch)
        [ "$#" -eq 1 ] || exit 2
        scan_watch "$state_root" list_devices
        ;;
    menu)
        [ "$#" -eq 1 ] || exit 2
        menu_devices
        ;;
    broadcast)
        [ "$#" -eq 2 ] || exit 2
        case $2 in
            on) broadcast_on ;;
            off) broadcast_off ;;
            *) exit 2 ;;
        esac
        ;;
    scan)
        [ "$#" -eq 1 ] || exit 2
        scan_devices
        ;;
    pair | connect | disconnect | forget)
        [ "$#" -eq 2 ] || exit 2
        device_action "$1" "$2"
        ;;
    *)
        printf 'usage: shell-bluetooth status | toggle | restore | devices | watch | menu | scan | broadcast on|off | pair ADDRESS | connect ADDRESS | disconnect ADDRESS | forget ADDRESS\n' >&2
        exit 2
        ;;
esac