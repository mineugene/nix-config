#!/bin/sh
set -eu

command=${0##*/}
root=$TEST_ROOT

tmux_list_sessions() {
    jq -r 'to_entries[] | "1\t\(.key)\t\(.value)\t1"' "$root/sessions"
}

tmux_has_session() {
    while [ "$1" != -t ]; do shift; done
    target=$2
    exact=false
    while [ "${target#=}" != "$target" ]; do target=${target#=}; exact=true; done
    jq -e --arg target "$target" --argjson exact "$exact" '
        keys | any(. == $target) or
        (($exact | not) and any(startswith($target)))
    ' "$root/sessions" >/dev/null
}

tmux_new_session() {
    name=
    directory=
    while [ "$#" -gt 0 ]; do
        [ "$1" != -s ] || { name=$2; shift 2; continue; }
        [ "$1" != -c ] || { directory=$2; shift 2; continue; }
        shift
    done
    if [ -n "${TEST_FAIL_CREATE:-}" ] || [ ! -d "$directory" ]; then
        printf 'create failed\n' >&2
        exit 1
    fi
    jq --arg name "$name" --arg directory "$directory" '.[$name] = $directory' \
        "$root/sessions" > "$root/sessions.next"
    mv "$root/sessions.next" "$root/sessions"
}

tmux_attach_session() {
    [ ! -t 0 ] || return
    printf 'open terminal failed: not a terminal\n' >&2
    exit 1
}

tmux_command() {
    terminal=false
    [ ! -t 0 ] || terminal=true
    jq -cn --argjson terminal "$terminal" --args '[$ARGS.positional, $terminal]' -- "$@" >> "$root/calls"
    action=$1
    shift
    case $action in
        list-sessions) tmux_list_sessions ;;
        has-session) tmux_has_session "$@" ;;
        new-session) tmux_new_session "$@" ;;
        attach-session) tmux_attach_session ;;
    esac
}

case $command in
    fzf)
        cat > "$root/choices"
        printf '%s\n%s\n' "${TEST_KEY:-}" "$TEST_ROW"
        ;;
    zoxide) printf '%s\n' "$TEST_DIRS" ;;
    tmux) tmux_command "$@" ;;
esac
