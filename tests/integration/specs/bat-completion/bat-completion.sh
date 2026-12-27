#!/bin/sh
set -eu

zshrc=${zshrc:?zshrc is required}
out=${out:?out is required}

completion_dir=$(
    grep -o '/nix/store/[^ "]*/share/zsh/site-functions' "$zshrc" \
        | grep 'bat-zsh-completions' \
        | head -n 1
)
test -n "$completion_dir"
test -f "$completion_dir/_bat"
grep -q '^#compdef bat' "$completion_dir/_bat"
zsh -n "$completion_dir/_bat"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
TMP="$tmp" completion_dir="$completion_dir" zsh -dfc '
    fpath=("$completion_dir" $fpath)
    autoload -Uz compinit
    compinit -d "$TMP/zcompdump"
    [[ ${_comps[bat]} == _bat ]]
'

mkdir -p "$out"
