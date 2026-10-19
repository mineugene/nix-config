#!/bin/sh
set -eu

fastfetch
printf 'Press any key to continue...'
saved=$(stty -g)
restore() {
    stty "$saved"
}
trap restore 0 HUP INT TERM
stty -icanon -echo min 1 time 0
dd if=/dev/tty bs=1 count=1 >/dev/null 2>&1 || true
restore
trap - 0 HUP INT TERM
