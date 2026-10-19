#!/bin/sh
set -eu
: "${commonHelpers:?}"
: "${networkCommon:?}"
# shellcheck source=/dev/null
. "$commonHelpers"
# shellcheck source=/dev/null
. "$networkCommon"

# The radio toggle is its own action; it must reach iwctl with the requested
# state and reject anything else. pkexec is stubbed to run the target directly.
export SHELL_NETWORK_LOG="$TMPDIR/network-wifi-actions"
: > "$SHELL_NETWORK_LOG"
network_env shell-network-listener wifi on
network_env shell-network-listener wifi off
test "$(cat "$SHELL_NETWORK_LOG")" = 'device wlan0 set-property Powered on
device wlan0 set-property Powered off'
: > "$SHELL_NETWORK_LOG"
if network_env shell-network-listener wifi maybe >/dev/null 2>&1; then
    echo 'shell-network-listener accepted an invalid wifi action' >&2
    exit 1
fi

# iwd powers every device on at startup, so the last toggle is stored and
# replayed when the session begins. The record is the only thing restored: a
# missing or unusable one leaves iwd's default alone.
network_power_file=$TMPDIR/network-user-state/mineugene-desktop/wifi-power
test "$(cat "$network_power_file")" = off
: > "$SHELL_NETWORK_LOG"
network_env shell-network-listener restore
test "$(cat "$SHELL_NETWORK_LOG")" = 'device wlan0 set-property Powered off'
printf 'on\n' > "$network_power_file"
: > "$SHELL_NETWORK_LOG"
network_env shell-network-listener restore
test "$(cat "$SHELL_NETWORK_LOG")" = 'device wlan0 set-property Powered on'
printf 'maybe\n' > "$network_power_file"
: > "$SHELL_NETWORK_LOG"
network_env shell-network-listener restore
test ! -s "$SHELL_NETWORK_LOG"
rm -f "$network_power_file"
network_env shell-network-listener restore
test ! -s "$SHELL_NETWORK_LOG"

printf '1048576\n' > "$TMPDIR/network-sys/class/net/wlan0/statistics/rx_bytes"
printf '524288\n' > "$TMPDIR/network-sys/class/net/wlan0/statistics/tx_bytes"
network_status=$(network_env shell-network-listener status)
printf '%s\n' "$network_status" | jq -e '
    .wifi.available == true and .wifi.state == "connected" and .wifi.connected == true and
    .wifi.internet == true and .wifi.interface == "wlan0" and .wifi.name == "Home WiFi" and
    .wifi.signal == 50 and .wifi.ip == "192.0.2.10/24" and
    .wifi.rx_bytes_per_second == 0 and .wifi.tx_bytes_per_second == 0 and
    .ethernet.available == false and .primary.kind == "wifi"
' >/dev/null
# No default route means no internet even while associated.
SHELL_NETWORK_ROUTE=0 network_env shell-network-listener status |
    jq -e '.wifi.connected == true and .wifi.internet == false' >/dev/null
# A powered-down radio keeps its control and reports it as off.
SHELL_NETWORK_POWERED=false SHELL_NETWORK_STATE=disconnected SHELL_NETWORK_LINKED=0 \
    network_env shell-network-listener status |
    jq -e '.wifi.available == true and .wifi.state == "off" and .wifi.connected == false' >/dev/null
SHELL_NETWORK_STATE=disconnected SHELL_NETWORK_LINKED=0 \
    network_env shell-network-listener status |
    jq -e '.wifi.available == true and .wifi.state == "disconnected" and .wifi.connected == false' >/dev/null
# An unassociated radio is administratively up but carries no signal, so
# operstate is down while the interface is still usable. It is disconnected,
# not unavailable, and its control must stay on the bar.
printf 'down\n' > "$TMPDIR/network-sys/class/net/wlan0/operstate"
SHELL_NETWORK_STATE=disconnected SHELL_NETWORK_LINKED=0 \
    network_env shell-network-listener status |
    jq -e '.wifi.available == true and .wifi.state == "disconnected"' >/dev/null
# Clearing IFF_UP is what makes the interface unusable and hides the control.
printf '0x1002\n' > "$TMPDIR/network-sys/class/net/wlan0/flags"
SHELL_NETWORK_STATE=disconnected SHELL_NETWORK_LINKED=0 \
    network_env shell-network-listener status |
    jq -e '.wifi.available == true and .wifi.state == "unavailable"' >/dev/null
printf '0x1003\n' > "$TMPDIR/network-sys/class/net/wlan0/flags"
printf 'up\n' > "$TMPDIR/network-sys/class/net/wlan0/operstate"

# A wired link and a wireless link coexist; wired wins the primary slot.
mkdir -p "$TMPDIR/network-fallback-sys/class/net/eno1" \
    "$TMPDIR/network-fallback-sys/class/net/wlan0/wireless"
printf 'up\n' > "$TMPDIR/network-fallback-sys/class/net/eno1/operstate"
printf '1\n' > "$TMPDIR/network-fallback-sys/class/net/eno1/carrier"
printf 'up\n' > "$TMPDIR/network-fallback-sys/class/net/wlan0/operstate"
printf '1\n' > "$TMPDIR/network-fallback-sys/class/net/wlan0/carrier"
SHELL_NETWORK_STATE=disconnected SHELL_NETWORK_LINKED=0 \
    SHELL_NETWORK_SYS_ROOT="$TMPDIR/network-fallback-sys" \
    network_env shell-network-listener status |
    jq -e '.ethernet.state == "connected" and .ethernet.connected == true and
           .ethernet.interface == "eno1" and .ethernet.ip == "198.51.100.5/24" and
           .wifi.available == true and .primary.kind == "ethernet"' >/dev/null

# iwd can be mid-restart when the listener first runs. The D-Bus call must be
# bounded so a hung daemon cannot block the only thread that emits state; the
# carrying wired link is still reported from sysfs.
cat > "$TMPDIR/network-bin/busctl-hang" <<'SH'
#!/bin/sh
exec sleep 600
SH
chmod +x "$TMPDIR/network-bin/busctl-hang"
SHELL_NETWORK_BUSCTL="$TMPDIR/network-bin/busctl-hang" \
    SHELL_NETWORK_SYS_ROOT="$TMPDIR/network-fallback-sys" \
    SHELL_NETWORK_TIMEOUT=1 \
    timeout 20 shell-network-listener status |
    jq -e '.ethernet.available == true and .ethernet.connected == true and
           .ethernet.interface == "eno1" and .primary.kind == "ethernet"' >/dev/null
