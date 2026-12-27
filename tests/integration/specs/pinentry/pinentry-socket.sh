#!/bin/sh
set -eu
: "${pinentry:?}" "${shellConfig:?}" "${socketTestSource:?}" "${waitHelpers:?}"

# shellcheck source=/dev/null
. "$waitHelpers"

work=$(mktemp -d)
shell_pid=
cleanup() {
    if [ -n "$shell_pid" ]; then
        kill "$shell_pid" 2>/dev/null || :
        wait "$shell_pid" 2>/dev/null || :
    fi
    rm -rf "$work"
}
trap cleanup 0
trap 'exit 1' HUP INT TERM

mkdir -p "$work/home" "$work/config" "$work/cache" "$work/runtime"
chmod 700 "$work/runtime"
cp "$shellConfig/Pinentry.qml" "$work/Pinentry.qml"
cp "$socketTestSource" "$work/pinentry-socket.qml"

socket="$work/runtime/shell-pinentry.sock"
export HOME="$work/home"
export XDG_CONFIG_HOME="$work/config"
export XDG_CACHE_HOME="$work/cache"
export XDG_RUNTIME_DIR="$work/runtime"
export SHELL_PINENTRY_SOCKET="$socket"
export QT_QPA_PLATFORM=offscreen
export QT_QPA_PLATFORMTHEME=
export QT_QUICK_CONTROLS_STYLE=Basic
export QT_QUICK_BACKEND=software

timeout 15s quickshell --no-color --path "$work/pinentry-socket.qml" >"$work/quickshell.log" 2>&1 &
shell_pid=$!
wait_until test -S "$socket"

printf '%s\n' \
    'SETTITLE Test' \
    'SETDESC Test key' \
    'SETPROMPT PIN:' \
    'SETERROR first error' \
    'SETREPEAT Repeat it' \
    'SETOK Continue' \
    'SETCANCEL Abort' \
    GETPIN \
    BYE |
    "$pinentry" >"$work/pinentry.out" 2>"$work/pinentry.err"

if ! wait "$shell_pid"; then
    shell_pid=
    cat "$work/quickshell.log" "$work/pinentry.err" >&2
    exit 1
fi
shell_pid=

if ! grep -Fq 'pinentry socket ok' "$work/quickshell.log"; then
    cat "$work/quickshell.log" "$work/pinentry.err" >&2
    exit 1
fi
grep -Fxq 'D s3cret' "$work/pinentry.out"
grep -Fxq 'S PIN_REPEATED' "$work/pinentry.out"
grep -Fxq 'OK' "$work/pinentry.out"

printf '%s\n' 'pinentry socket ok'
