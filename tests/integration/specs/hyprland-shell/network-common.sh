#!/bin/sh
set -eu
: "${TMPDIR:?}"

export SHELL_NETWORK_LOG="$TMPDIR/network-wifi-actions"

# wlan0 is wireless and carrying; no ethernet interface exists, which
# is what must hide the Ethernet control on this machine. iwd is stubbed over
# its D-Bus API and systemd-networkd addressing over `ip`.
mkdir -p "$TMPDIR/network-bin" "$TMPDIR/network-sys/class/net/wlan0/statistics" \
    "$TMPDIR/network-sys/class/net/wlan0/wireless" "$TMPDIR/network-state"
printf 'up\n' > "$TMPDIR/network-sys/class/net/wlan0/operstate"
printf '1\n' > "$TMPDIR/network-sys/class/net/wlan0/carrier"
printf '0x1003\n' > "$TMPDIR/network-sys/class/net/wlan0/flags"

cat > "$TMPDIR/network-bin/busctl" <<'SH'
#!/bin/sh
set -eu
case "$*" in
    'tree net.connman.iwd')
        printf '%s\n' \
            'net.connman.iwd' \
            '└─/net/connman/iwd' \
            '  └─/net/connman/iwd/0' \
            '    └─/net/connman/iwd/0/1' \
            '      └─/net/connman/iwd/0/1/686f6d65_psk'
        ;;
    *'get-property net.connman.iwd /net/connman/iwd/0/1 net.connman.iwd.Device Name') printf '{"type":"s","data":"wlan0"}\n' ;;
    *'get-property net.connman.iwd /net/connman/iwd/0/1 net.connman.iwd.Device Powered') printf '{"type":"b","data":%s}\n' "${SHELL_NETWORK_POWERED:-true}" ;;
    *'get-property net.connman.iwd /net/connman/iwd/0/1 net.connman.iwd.Station State') printf '{"type":"s","data":"%s"}\n' "${SHELL_NETWORK_STATE:-connected}" ;;
    *'get-property net.connman.iwd /net/connman/iwd/0/1 net.connman.iwd.Station Scanning') printf '{"type":"b","data":%s}\n' "${SHELL_NETWORK_SCANNING:-false}" ;;
    *'get-property net.connman.iwd /net/connman/iwd/0/1 net.connman.iwd.Station ConnectedNetwork') [ "${SHELL_NETWORK_LINKED:-1}" = 1 ] || exit 1; printf '{"type":"o","data":"/net/connman/iwd/0/1/686f6d65_psk"}\n' ;;
    *'get-property net.connman.iwd /net/connman/iwd/0/1/686f6d65_psk net.connman.iwd.Network Name') printf '{"type":"s","data":"%s"}\n' "${SHELL_NETWORK_SSID:-Home WiFi}" ;;
    *'get-property net.connman.iwd /net/connman/iwd/0/1/686f6d65_psk net.connman.iwd.Network Type') printf '{"type":"s","data":"%s"}\n' "${SHELL_NETWORK_SECURITY:-psk}" ;;
    *'get-property net.connman.iwd /net/connman/iwd/0/1/686f6d65_psk net.connman.iwd.Network KnownNetwork') [ "${SHELL_NETWORK_KNOWN:-1}" = 1 ] || exit 1; printf '{"type":"o","data":"/net/connman/iwd/0/1/686f6d65_psk/known"}\n' ;;
    *'get-property net.connman.iwd /net/connman/iwd/0/1/63616665_open net.connman.iwd.Network Name') printf '{"type":"s","data":"Cafe"}\n' ;;
    *'get-property net.connman.iwd /net/connman/iwd/0/1/63616665_open net.connman.iwd.Network Type') printf '{"type":"s","data":"open"}\n' ;;
    *'call net.connman.iwd /net/connman/iwd/0/1 net.connman.iwd.Station GetOrderedNetworks')
        [ -z "${SCAN_TEST_CALLS:-}" ] || printf 'networks\n' >> "$SCAN_TEST_CALLS"
        printf '{"type":"a(on)","data":[[%s]]}\n' "${SHELL_NETWORK_ORDER:-[\"/net/connman/iwd/0/1/686f6d65_psk\",${SHELL_NETWORK_SIGNAL:--5000}]}"
        ;;
    *) exit 1 ;;
esac
SH
chmod +x "$TMPDIR/network-bin/busctl"

cat > "$TMPDIR/network-bin/ip" <<'SH'
#!/bin/sh
set -eu
case "$*" in
    '-4 -o addr show dev wlan0') printf '%s\n' "2: wlan0    inet ${SHELL_NETWORK_ADDRESS:-192.0.2.10}/24 brd 192.0.2.255 scope global wlan0" ;;
    '-4 route show default dev wlan0') [ "${SHELL_NETWORK_ROUTE:-1}" = 1 ] && printf '%s\n' 'default via 192.0.2.1 dev wlan0' ;;
    '-4 -o addr show dev eno1') printf '%s\n' "3: eno1    inet ${SHELL_NETWORK_ETHERNET_ADDRESS:-198.51.100.5}/24 brd 198.51.100.255 scope global eno1" ;;
    '-4 route show default dev eno1') printf '%s\n' 'default via 198.51.100.1 dev eno1' ;;
    *) exit 1 ;;
esac
SH
chmod +x "$TMPDIR/network-bin/ip"

cat > "$TMPDIR/network-bin/pkexec" <<'SH'
#!/bin/sh
set -eu
exec "$@"
SH
chmod +x "$TMPDIR/network-bin/pkexec"

cat > "$TMPDIR/network-bin/iwctl" <<'SH'
#!/bin/sh
set -eu
printf '%s\n' "$*" >> "$SHELL_NETWORK_LOG"
SH
chmod +x "$TMPDIR/network-bin/iwctl"

cat > "$TMPDIR/network-bin/rofi" <<'SH'
#!/bin/sh
set -eu
cat > /dev/null
case " $* " in
    *' -password '*) printf '%s\n' "${SHELL_NETWORK_PASSPHRASE:-}" ;;
    *) printf '%s\n' "${SHELL_NETWORK_PROMPT:-}" ;;
esac
SH
chmod +x "$TMPDIR/network-bin/rofi"

cat > "$TMPDIR/network-bin/desktop-theme" <<'SH'
#!/bin/sh
set -eu
printf '%s\n' "${SHELL_NETWORK_THEME_MODE:-dark}"
SH
chmod +x "$TMPDIR/network-bin/desktop-theme"

cat > "$TMPDIR/network-bin/monitor-topology" <<'SH'
#!/bin/sh
set -eu
printf '%s\n' 'DP-1'
SH
chmod +x "$TMPDIR/network-bin/monitor-topology"

network_env() {
    SHELL_NETWORK_BUSCTL="${SHELL_NETWORK_BUSCTL:-$TMPDIR/network-bin/busctl}" \
        SHELL_NETWORK_DESKTOP_THEME="${SHELL_NETWORK_DESKTOP_THEME:-$TMPDIR/network-bin/desktop-theme}" \
        SHELL_NETWORK_IP="${SHELL_NETWORK_IP:-$TMPDIR/network-bin/ip}" \
        SHELL_NETWORK_IWCTL="${SHELL_NETWORK_IWCTL:-$TMPDIR/network-bin/iwctl}" \
        SHELL_NETWORK_MONITOR_TOPOLOGY="${SHELL_NETWORK_MONITOR_TOPOLOGY:-$TMPDIR/network-bin/monitor-topology}" \
        SHELL_NETWORK_ORDER="${SHELL_NETWORK_ORDER:-}" \
        SHELL_NETWORK_PKEXEC="${SHELL_NETWORK_PKEXEC:-$TMPDIR/network-bin/pkexec}" \
        SHELL_NETWORK_ROFI="${SHELL_NETWORK_ROFI:-$TMPDIR/network-bin/rofi}" \
        SHELL_NETWORK_SYS_ROOT="${SHELL_NETWORK_SYS_ROOT:-$TMPDIR/network-sys}" \
        SHELL_NETWORK_STATE_ROOT="${SHELL_NETWORK_STATE_ROOT:-$TMPDIR/network-state}" \
        SHELL_NETWORK_STATE_HOME="${SHELL_NETWORK_STATE_HOME:-$TMPDIR/network-user-state}" \
        "$@"
}
