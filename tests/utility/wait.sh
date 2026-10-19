#!/bin/sh

check_wait_attempt() {
    if [ "$1" -lt "${TEST_WAIT_ATTEMPTS:-600}" ]; then
        return 0
    fi
    printf 'timed out waiting for: %s\n' "$2" >&2
    return 1
}

wait_until() {
    test_wait_attempt=0
    until "$@"; do
        test_wait_attempt=$((test_wait_attempt + 1))
        check_wait_attempt "$test_wait_attempt" "$*" || return 1
        sleep 0.1
    done
}
