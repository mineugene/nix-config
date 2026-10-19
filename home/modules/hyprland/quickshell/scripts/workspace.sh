#!/bin/sh
set -eu

hyprctl=${SHELL_WORKSPACE_HYPRCTL:-hyprctl}
jq=${SHELL_WORKSPACE_JQ:-jq}
ui_confirm=${SHELL_WORKSPACE_UI_CONFIRM:-ui-confirm}

usage() {
    printf 'usage: shell-workspace 1..9 | next | close\n' >&2
    exit 2
}

[ "$#" -eq 1 ] || usage

active=$("$hyprctl" activeworkspace -j 2>/dev/null) || active='{}'

case $1 in
    [1-9])
        exec "$hyprctl" dispatch "hl.dsp.focus({ workspace = $1 })"
        ;;
    next)
        windows=$(printf '%s' "$active" | "$jq" -r '.windows // 0')
        # An empty active workspace is already the next workspace.
        [ "${windows:-0}" -eq 0 ] && exit 0
        workspaces=$("$hyprctl" workspaces -j 2>/dev/null) || workspaces='[]'
        # shellcheck disable=SC2016
        next=$(printf '%s' "$workspaces" | "$jq" -r '
            [ .[] | select(.id >= 1 and .id <= 9) | .id ] as $ids
            | ([ range(1; 10) | select(. as $id | ($ids | index($id)) | not) ] | .[0]) // empty
        ')
        [ -n "$next" ] || exit 0
        "$hyprctl" dispatch "hl.dsp.focus({ workspace = $next })"
        ;;
    close)
        id=$(printf '%s' "$active" | "$jq" -r '.id // empty')
        case ${id:-} in
            '' | *[!0-9]*) exit 0 ;;
        esac
        [ "$id" -ge 1 ] && [ "$id" -le 9 ] || exit 0
        windows=$(printf '%s' "$active" | "$jq" -r '.windows // 0')
        if [ "${windows:-0}" -gt 0 ]; then
            noun=windows
            [ "$windows" -eq 1 ] && noun=window
            if ! "$ui_confirm" "Close workspace $id and its $windows $noun?" "Close workspace"; then
                exit 0
            fi
            clients=$("$hyprctl" clients -j 2>/dev/null) || clients='[]'
            # shellcheck disable=SC2016
            addresses=$(printf '%s' "$clients" | "$jq" -r --argjson id "$id" '
                .[] | select(.workspace.id == $id) | .address
            ')
            printf '%s\n' "$addresses" | while IFS= read -r address; do
                [ -n "$address" ] || continue
                "$hyprctl" dispatch "hl.dsp.window.close({ address = '$address' })"
            done
        fi
        workspaces=$("$hyprctl" workspaces -j 2>/dev/null) || workspaces='[]'
        # shellcheck disable=SC2016
        target=$(printf '%s' "$workspaces" | "$jq" -r --argjson id "$id" '
            [ .[] | select(.id >= 1 and .id <= 9 and .id != $id and .windows > 0) | .id ]
            | if length > 0 then
                (map(select(. < $id)) | max) // min
              elif $id > 1 then
                $id - 1
              else
                empty
              end
        ')
        [ -n "$target" ] || exit 0
        "$hyprctl" dispatch "hl.dsp.focus({ workspace = $target })"
        ;;
    *)
        usage
        ;;
esac
