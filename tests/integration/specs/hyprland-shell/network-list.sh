#!/bin/sh
set -eu
: "${commonHelpers:?}"
: "${networkCommon:?}"
# shellcheck source=/dev/null
. "$commonHelpers"
# shellcheck source=/dev/null
. "$networkCommon"

# The network list carries each entry's position, so a row can select by index
# without interpolating an SSID into a shell command.
network_list=$(network_env shell-network-listener networks)
printf '%s\n' "$network_list" | jq -e '
    .scanning == false and (.networks | length) == 1 and
    .networks[0].index == 0 and .networks[0].ssid == "Home WiFi" and
    .networks[0].security == "psk" and .networks[0].signal == 50 and
    .networks[0].known == true and .networks[0].connected == true and
    (.top | length) == 1
' >/dev/null
: > "$TMPDIR/network-state/scanning"
network_env shell-network-listener networks | jq -e '.scanning == true' >/dev/null
rm -f "$TMPDIR/network-state/scanning"

# The popup list leads with the connected network even when a stronger unknown
# one is in range, while `networks` keeps iwd's order, which is what a row
# selects by.
SHELL_NETWORK_ORDER='["/net/connman/iwd/0/1/63616665_open",-3000],["/net/connman/iwd/0/1/686f6d65_psk",-8000]' \
    network_env shell-network-listener networks | jq -e '
        .networks[0].ssid == "Cafe" and .networks[0].connected == false and
        .networks[0].index == 0 and .networks[0].known == false and
        .networks[1].ssid == "Home WiFi" and .networks[1].connected == true and
        .networks[1].index == 1 and
        .top[0].ssid == "Home WiFi" and .top[1].ssid == "Cafe"
    ' >/dev/null

# The watch helper does no list work while nothing is scanning, and emits the
# list once, with scanning cleared, for a scan that has finished.
test "$(network_env timeout 3 shell-network-listener watch 2>/dev/null | wc -l)" -eq 0
check_scan_watch "$TMPDIR/network-state" network_env exec shell-network-listener

# The full list is a Rofi menu; the chosen row comes back as an index, so the
# connect acts on the same numbered entry the inline rows use.
: > "$SHELL_NETWORK_LOG"
SHELL_NETWORK_PROMPT=0 network_env shell-network-listener menu
test "$(cat "$SHELL_NETWORK_LOG")" = 'station wlan0 disconnect'
: > "$SHELL_NETWORK_LOG"
SHELL_NETWORK_KNOWN=0 SHELL_NETWORK_LINKED=0 SHELL_NETWORK_STATE=disconnected \
    SHELL_NETWORK_PROMPT=0 SHELL_NETWORK_PASSPHRASE='correct horse' \
    network_env shell-network-listener menu
test "$(cat "$SHELL_NETWORK_LOG")" = '--passphrase=correct horse station wlan0 connect Home WiFi'

# Connecting to an unknown network prompts for a passphrase and hands it to
# the privileged iwctl call.
: > "$SHELL_NETWORK_LOG"
SHELL_NETWORK_KNOWN=0 SHELL_NETWORK_PASSPHRASE='correct horse' \
    network_env shell-network-listener connect 0
test "$(cat "$SHELL_NETWORK_LOG")" = '--passphrase=correct horse station wlan0 connect Home WiFi'
: > "$SHELL_NETWORK_LOG"
network_env shell-network-listener forget 0
test "$(cat "$SHELL_NETWORK_LOG")" = 'known-networks Home WiFi forget'
: > "$SHELL_NETWORK_LOG"
network_env shell-network-listener disconnect
test "$(cat "$SHELL_NETWORK_LOG")" = 'station wlan0 disconnect'

cat > "$TMPDIR/network-bin/date" <<'SH'
#!/bin/sh
set -eu
count=0
[ ! -f "$SHELL_NETWORK_DATE_COUNT" ] || read -r count < "$SHELL_NETWORK_DATE_COUNT"
count=$((count + 1))
printf '%s\n' "$count" > "$SHELL_NETWORK_DATE_COUNT"
# Each sample advances the clock by two seconds, so a rate is computable on
# any iteration after the byte counters change.
printf '%s\n' "$((100 + 2 * (count - 1)))"
SH
chmod +x "$TMPDIR/network-bin/date"
printf '1048576\n' > "$TMPDIR/network-sys/class/net/wlan0/statistics/rx_bytes"
printf '524288\n' > "$TMPDIR/network-sys/class/net/wlan0/statistics/tx_bytes"
SHELL_NETWORK_BUSCTL="$TMPDIR/network-bin/busctl" \
    SHELL_NETWORK_IP="$TMPDIR/network-bin/ip" \
    SHELL_NETWORK_SYS_ROOT="$TMPDIR/network-sys" \
    SHELL_NETWORK_STATE_ROOT="$TMPDIR/network-state" \
    SHELL_NETWORK_DATE="$TMPDIR/network-bin/date" \
    SHELL_NETWORK_DATE_COUNT="$TMPDIR/network-date-count" \
    SHELL_NETWORK_INTERVAL=0.01 \
    shell-network-listener listen > "$TMPDIR/network-listener" &
network_pid=$!
wait_until has_lines "$TMPDIR/network-listener" 1
printf '3145728\n' > "$TMPDIR/network-sys/class/net/wlan0/statistics/rx_bytes"
printf '1572864\n' > "$TMPDIR/network-sys/class/net/wlan0/statistics/tx_bytes"
rate_seen() {
    jq -e 'select(.wifi.rx_bytes_per_second == 1048576 and .wifi.tx_bytes_per_second == 524288)' \
        "$TMPDIR/network-listener" >/dev/null 2>&1
}
wait_until rate_seen
kill "$network_pid" >/dev/null 2>&1 || true
wait "$network_pid" >/dev/null 2>&1 || true
