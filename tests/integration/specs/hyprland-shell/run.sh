#!/bin/sh
set -eu
: "${specs:?}" "${out:?}"

for spec in $specs; do
    sh "$spec"
done

touch "$out"
