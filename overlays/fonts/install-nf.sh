#!/bin/sh
set -eu
: "${weights:?}" "${out:?}"

runHook preInstall

mkdir -p "$out/share/fonts/truetype"
# Both variants share one buildEnv, so the names must not repeat `$weight.ttc`.
for weight in $weights; do
    install -m644 "$weight"/*.ttc "$out/share/fonts/truetype/$weight-NF.ttc"
done

runHook postInstall
