#!/bin/sh
set -eu
: "${testScript:?}" "${shortenPath:?}" "${displayName:?}" "${yubikeyTouch:?}" "${switcherTest:?}" "${switcherHelpers:?}" "${tmuxSessionSwitcher:?}" "${out:?}"

dash "$testScript" "$shortenPath" "$displayName" "$yubikeyTouch" "$TMPDIR/tmux-scripts"
export PYTHONPATH="$switcherHelpers${PYTHONPATH:+:$PYTHONPATH}"
python3 "$switcherTest" "$tmuxSessionSwitcher"
touch "$out"
