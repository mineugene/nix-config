#!/bin/sh
# Drops patcher output that the rename pass renders moot, so real warnings
# stay visible.

set -eu

if [ "$#" -eq 0 ]; then
    echo "usage: filter-patch-log.sh LOG..." >&2
    exit 2
fi

for log in "$@"; do
    grep -v \
        -e '^The glyph named ' \
        -e '^But its name indicates ' \
        -e '^ERROR: ====-< Family (ID 1) *too long' \
        -e '^WARNING: Parsing the font names failed' \
        "$log" || [ "$?" -eq 1 ]
done
