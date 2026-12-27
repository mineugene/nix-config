#!/bin/sh
set -eu
: "${protocolTest:?}" "${socketTest:?}" "${pinentry:?}" "${out:?}"

python3 "$protocolTest" "$pinentry"
sh "$socketTest"
touch "$out"
