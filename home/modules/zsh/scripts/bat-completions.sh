#!/bin/sh
set -eu
: "${out:?}"

completion_dir="$out/share/zsh/site-functions"
mkdir -p "$completion_dir"
bat --completion zsh > "$completion_dir/_bat"
