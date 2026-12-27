#!/bin/sh
set -eu
: "${etc:?}" "${out:?}"

rules=$etc/etc/udev/rules.d/70-u2f.rules

if ! grep -q '^[^#].*uaccess' "$rules"; then
    printf 'missing FIDO2 device access rules: %s\n' "$rules" >&2
    exit 1
fi

touch "$out"
