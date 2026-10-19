#!/bin/sh

# iwd and BlueZ power every radio on at startup and keep no record of the last
# user choice, so the bar stores it beside the desktop theme.

radio_power_read() {
    [ -r "$1" ] || return 1
    IFS= read -r radio_power_state < "$1" || return 1
    case $radio_power_state in
        on | off) printf '%s\n' "$radio_power_state" ;;
        *) return 1 ;;
    esac
}

radio_power_write() {
    radio_power_dir=${1%/*}
    mkdir -p "$radio_power_dir"
    radio_power_tmp=$(mktemp "$radio_power_dir/.radio-power.XXXXXX")
    printf '%s\n' "$2" > "$radio_power_tmp"
    mv "$radio_power_tmp" "$1"
}

# The daemon may still be starting when the session begins, so the restore is
# bounded rather than a single attempt. A host without the radio has nothing to
# apply, so the unit warns instead of failing on every login.
radio_power_restore() {
    radio_power_wanted=$(radio_power_read "$1") || return 0
    radio_power_tries=0
    while [ "$radio_power_tries" -lt "${RADIO_POWER_RESTORE_TRIES:-20}" ]; do
        if "$2" "$radio_power_wanted" >/dev/null 2>&1; then
            return 0
        fi
        radio_power_tries=$((radio_power_tries + 1))
        sleep 0.5
    done
    printf 'radio power restore: %s was not applied\n' "$radio_power_wanted" >&2
    return 0
}
