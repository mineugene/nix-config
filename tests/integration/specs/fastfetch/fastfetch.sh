#!/bin/sh
# shellcheck disable=SC2016
set -eu
: "${configFile:?}" "${hasFastfetch:?}" "${moduleSource:?}" "${out:?}"

test "$hasFastfetch" = 1

jq -e '
    .logo.type == "none"
    and .modules[0:4] == [
        "os",
        "kernel",
        "shell",
        "wm"
    ]
    and .modules[4].type == "command"
    and .modules[4].key == "Terminal"
    and .modules[5:] == [
        {
            "type": "cpu",
            "format": "{name} ({cores-physical} cores/{cores-logical} threads)"
        },
        "gpu",
        {
            "type": "memory",
            "format": "{total}"
        },
        "locale",
        {
            "type": "bootmgr",
            "key": "Secure Boot",
            "format": "{4}"
        },
        "break",
        "colors"
    ]
' "$configFile"

terminal_command=$(jq -r '.modules[4].text' "$configFile")
test "$(env -i TERM_PROGRAM=ghostty TERM_PROGRAM_VERSION=1.2.3 "$terminal_command")" = "Ghostty 1.2.3"
test "$(env -i TERM=linux "$terminal_command")" = "Linux console"

fake_bin=$(mktemp -d)
trap 'rm -rf "$fake_bin"' EXIT
cat > "$fake_bin/tmux" <<'EOF'
#!/bin/sh
case "$*" in
    *client_termname*) printf '%s\n' 'xterm-ghostty' ;;
    *client_termtype*) printf '%s\n' 'ghostty 1.2.3' ;;
    *) exit 1 ;;
esac
EOF
chmod +x "$fake_bin/tmux"
test "$(env -i TMUX=1 TERM_PROGRAM=tmux TERM_PROGRAM_VERSION=3.8 PATH="$fake_bin:/usr/bin:/bin" "$terminal_command")" = "Ghostty 1.2.3"

if grep -Eq 'loginExtra|autostart|programs\.zsh|getty' "$moduleSource"; then
    echo "Hyprland module must not auto-run fastfetch" >&2
    exit 1
fi

touch "$out"
