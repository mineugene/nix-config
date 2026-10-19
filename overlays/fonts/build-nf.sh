#!/bin/sh
set -eu
: "${fontDir:?}" "${weights:?}" "${filterLog:?}" "${renameFamilies:?}"

runHook preBuild

pids=
for weight in $weights; do
    nerd-font-patcher --quiet --complete --careful --variable-width-glyphs \
        --outputdir "$weight" "$fontDir/$weight.ttc" \
        > "$weight.log" 2>&1 &
    pids="$pids $!"
done
for pid in $pids; do
    wait "$pid"
done
sh "$filterLog" ./*.log
for weight in $weights; do
    python3 "$renameFamilies" "$weight"/*.ttc
done

runHook postBuild
