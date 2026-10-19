#!/bin/sh
set -eu
: "${waitHelpers:?}"
# shellcheck source=/dev/null
. "$waitHelpers"

scan_watch_has_sampled() {
    [ "$(wc -l < "$scan_calls")" -ge 3 ]
}

scan_watch_has_finished() {
    jq -es 'length >= 2 and last.scanning == false' "$scan_output" >/dev/null
}

check_scan_watch() (
    scan_state=$1
    shift
    scan_calls="$scan_state/calls"
    scan_output="$scan_state/watch"
    : > "$scan_calls"
    : > "$scan_state/scanning"
    SCAN_TEST_CALLS="$scan_calls" "$@" watch > "$scan_output" &
    scan_pid=$!
    trap 'kill "$scan_pid" 2>/dev/null || :; wait "$scan_pid" 2>/dev/null || :; rm -f "$scan_state/scanning"' 0
    wait_until scan_watch_has_sampled
    rm -f "$scan_state/scanning"
    wait_until scan_watch_has_finished
    jq -es 'map(.scanning) == [true, false]' "$scan_output" >/dev/null
)

has_lines() {
    [ "$(wc -l < "$1")" -ge "$2" ]
}
