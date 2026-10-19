#!/bin/sh
set -eu

pretty_name() {
    case "$1" in
        ghostty | xterm-ghostty) printf '%s' "Ghostty" ;;
        kitty | xterm-kitty) printf '%s' "kitty" ;;
        linux) printf '%s' "Linux console" ;;
        *) printf '%s' "$1" ;;
    esac
}

if [ -n "${TMUX:-}" ] && command -v tmux >/dev/null 2>&1; then
    term=$(tmux display-message -p '#{client_termname}' 2>/dev/null || :)
    type=$(tmux display-message -p '#{client_termtype}' 2>/dev/null || :)
    if [ -n "$term" ]; then
        pretty_name "$term"
        case "$term:$type" in
            ghostty:* | xterm-ghostty:ghostty\ *) printf ' %s' "${type#ghostty }" ;;
            kitty:* | xterm-kitty:kitty\ *) printf ' %s' "${type#kitty }" ;;
        esac
        printf '\n'
        exit 0
    fi
fi

if [ -n "${TERM_PROGRAM:-}" ] && [ "$TERM_PROGRAM" != "tmux" ] && [ "$TERM_PROGRAM" != "screen" ]; then
    pretty_name "$TERM_PROGRAM"
    if [ -n "${TERM_PROGRAM_VERSION:-}" ]; then
        printf ' %s' "$TERM_PROGRAM_VERSION"
    fi
    printf '\n'
    exit 0
fi

pretty_name "${TERM:-terminal}"
printf '\n'
