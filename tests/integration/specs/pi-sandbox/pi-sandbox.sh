#!/usr/bin/env bash
# This script requires Bash.
# shellcheck disable=SC2016,SC2154
set -euo pipefail

root=/tmp/pi-sandbox-check
rm -rf "$root"
mkdir -p "$root"/ro "$root"/rw "$root"/blocked "$root"/ro-blocked "$root"/repo "$root"/repo/sub "$root"/repo/.githooks
printf 'read-only\n' > "$root/ro/file"
printf 'read-write\n' > "$root/rw/file"
printf 'secret\n' > "$root/blocked/secret"
chmod +x "$root"

fail() {
    printf 'pi-sandbox check failed: %s\n' "$*" >&2
    exit 1
}

expect_fail() {
    if "$@" > "$root/fail.out" 2>&1; then
        cat "$root/fail.out" >&2
        fail "expected failure: $*"
    fi
}

run() {
    local dir=$1
    shift
    (cd "$dir" && "$@")
}

git_repo() {
    git -C "$root/repo" init -q
    git -C "$root/repo" config user.email check@example.invalid
    git -C "$root/repo" config user.name Check
    git -C "$root/repo" config core.hooksPath .githooks
    printf 'tracked\n' > "$root/repo/README"
    printf '#!%s\nexit 0\n' "$BASH" > "$root/repo/.githooks/pre-commit"
    chmod +x "$root/repo/.githooks/pre-commit"
    git -C "$root/repo" add README .githooks/pre-commit
    git -C "$root/repo" -c commit.gpgsign=false commit -q -m init
}

git_repo
ln -s "$root/blocked" "$root/link-to-blocked"

# Argument parsing.
run "$root/repo" "$launcher" -- -c 'printf "%s" "$1"' bash --resume | grep -qx -- '--resume' ||
    fail "arguments after -- must pass to the command"
expect_fail "$launcher" --unknown
expect_fail "$launcher" -w
expect_fail "$launcher" -r

# Path refusal after symlink resolution.
expect_fail "$launcher" -w "$root/blocked" -- -c true
expect_fail "$launcher" -r "$root/blocked/secret" -- -c true
expect_fail "$launcher" -w "$root/link-to-blocked" -- -c true
expect_fail "$launcher" -w "$root" -- -c true
expect_fail "$launcher" -r "$root/ro-blocked" -- -c true
expect_fail run "$root/blocked" "$launcher" -- -c true

# Only declared mounts and minimal system paths are visible.
run "$root/repo" "$launcher" -- -c '
    set -eu
    test ! -e /run/secrets
    test ! -e /home/pi-sandbox-check/.ssh
    test ! -e /tmp/pi-sandbox-check/blocked
    test "$(cat /tmp/pi-sandbox-check/ro/file)" = read-only
    test "$(cat /tmp/pi-sandbox-check/rw/file)" = read-write
    printf written > /tmp/pi-sandbox-check/rw/new
    if printf bad > /tmp/pi-sandbox-check/ro/new 2>/dev/null; then exit 1; fi
    if printf bad > /tmp/pi-sandbox-check/ro/file 2>/dev/null; then exit 1; fi
    test "$PI_SANDBOX_SET" = set-value
    test -z "${UNSET_PASS_THROUGH:-}"
'
test "$(cat "$root/rw/new")" = written || fail "read-write mount did not persist"

# Default blocked paths are hidden without explicit configuration.
run "$root/repo" "$defaultLauncher" -- -c '
    set -eu
    test ! -e /run/secrets
    test ! -e /home/pi-sandbox-check/.ssh
    test ! -e /run/user
    test ! -e /nix/var/nix/daemon-socket/socket
'

# Repository is writable while git config and hooks stay read-only.
run "$root/repo/sub" "$launcher" -- -c '
    set -eu
    printf change >> /tmp/pi-sandbox-check/repo/README
    git -C /tmp/pi-sandbox-check/repo add README
    git -C /tmp/pi-sandbox-check/repo -c commit.gpgsign=false commit -q -m inside
    if printf bad >> /tmp/pi-sandbox-check/repo/.git/config 2>/dev/null; then exit 1; fi
    if touch /tmp/pi-sandbox-check/repo/.git/hooks/pre-commit 2>/dev/null; then exit 1; fi
    if touch /tmp/pi-sandbox-check/repo/.githooks/new 2>/dev/null; then exit 1; fi
'
git -C "$root/repo" log --oneline | grep -q inside || fail "commit inside sandbox missing"

# Linked worktree shares the protected git common directory.
git -C "$root/repo" worktree add -q "$root/worktree" -b worktree
run "$root/worktree" "$launcher" -- -c '
    set -eu
    printf wt > new-file
    if printf bad >> /tmp/pi-sandbox-check/repo/.git/config 2>/dev/null; then exit 1; fi
'

# Network isolation: no host interfaces without proxy.
run "$root/repo" "$launcher" -- -c '
    set -eu
    test "$(tail -n +3 /proc/net/dev | cut -d: -f1 | tr -d " ")" = lo
    test -z "${HTTP_PROXY:-}"
'

# Proxy wiring forwards sandbox loopback to the configured egress socket.
cat > "$root/proxy-handler" <<'HANDLER'
#!/bin/sh
printf 'HTTP/1.0 200 OK\r\n\r\nproxy-ok\n'
HANDLER
chmod +x "$root/proxy-handler"
socat UNIX-LISTEN:"$root/proxy.sock",reuseaddr,fork EXEC:"$root/proxy-handler" &
proxy_pid=$!
cleanup() {
    kill "$proxy_pid" 2>/dev/null || true
    wait "$proxy_pid" 2>/dev/null || true
}
trap cleanup EXIT
for _ in $(seq 1 100); do
    [[ -S "$root/proxy.sock" ]] && break
    sleep 0.02
done
[[ -S "$root/proxy.sock" ]] || fail "proxy socket was not created"

run "$root/repo" "$proxyLauncher" -- -c '
    set -eu
    test "$HTTP_PROXY" = http://127.0.0.1:18080
    test "$HTTPS_PROXY" = http://127.0.0.1:18080
    for _ in $(seq 1 100); do
        if exec 3<>/dev/tcp/127.0.0.1/18080 2>/dev/null; then break; fi
        sleep 0.02
    done
    printf "GET / HTTP/1.0\r\n\r\n" >&3
    response=$(cat <&3)
    exec 3>&-
    case "$response" in *proxy-ok*) ;; *) exit 1 ;; esac
'

printf 'pi-sandbox checks passed\n' > "$out"
