#!/usr/bin/env bash
# This script requires Bash.
# shellcheck disable=SC2016,SC2154
set -euo pipefail

root=/tmp/pi-sandbox-check
rm -rf "$root"
mkdir -p "$root"/ro "$root"/rw "$root"/blocked "$root"/ro-blocked "$root"/repo "$root"/repo/sub "$root"/repo/.githooks
printf 'read-only\n' > "$root/ro/file"
printf 'read-write\n' > "$root/rw/file"
printf 'secret\n' > "$root/blocked/secret"
chmod +x "$root"

fail() {
    printf 'pi-sandbox check failed: %s\n' "$*" >&2
    exit 1
}

expect_fail() {
    if "$@" > "$root/fail.out" 2>&1; then
        cat "$root/fail.out" >&2
        fail "expected failure: $*"
    fi
}

run() {
    local dir=$1
    shift
    (cd "$dir" && "$@")
}

git_repo() {
    git -C "$root/repo" init -q
    git -C "$root/repo" config user.email check@example.invalid
    git -C "$root/repo" config user.name Check
    git -C "$root/repo" config core.hooksPath .githooks
    printf 'tracked\n' > "$root/repo/README"
    printf '#!%s\nexit 0\n' "$BASH" > "$root/repo/.githooks/pre-commit"
    chmod +x "$root/repo/.githooks/pre-commit"
    git -C "$root/repo" add README .githooks/pre-commit
    git -C "$root/repo" -c commit.gpgsign=false commit -q -m init
}

git_repo
ln -s "$root/blocked" "$root/link-to-blocked"

# Argument parsing.
run "$root/repo" "$launcher" -- -c 'printf "%s" "$1"' bash --resume | grep -qx -- '--resume' ||
    fail "arguments after -- must pass to the command"
expect_fail "$launcher" --unknown
expect_fail "$launcher" -w
expect_fail "$launcher" -r

# Path refusal after symlink resolution.
expect_fail "$launcher" -w "$root/blocked" -- -c true
expect_fail "$launcher" -r "$root/blocked/secret" -- -c true
expect_fail "$launcher" -w "$root/link-to-blocked" -- -c true
expect_fail "$launcher" -w "$root" -- -c true
expect_fail "$launcher" -r "$root/ro-blocked" -- -c true
expect_fail run "$root/blocked" "$launcher" -- -c true

# Only declared mounts and minimal system paths are visible.
run "$root/repo" "$launcher" -- -c '
    set -eu
    test ! -e /run/secrets
    test ! -e /home/pi-sandbox-check/.ssh
    test ! -e /tmp/pi-sandbox-check/blocked
    test "$(cat /tmp/pi-sandbox-check/ro/file)" = read-only
    test "$(cat /tmp/pi-sandbox-check/rw/file)" = read-write
    printf written > /tmp/pi-sandbox-check/rw/new
    if printf bad > /tmp/pi-sandbox-check/ro/new 2>/dev/null; then exit 1; fi
    if printf bad > /tmp/pi-sandbox-check/ro/file 2>/dev/null; then exit 1; fi
    test "$PI_SANDBOX_SET" = set-value
    test -z "${UNSET_PASS_THROUGH:-}"
'
test "$(cat "$root/rw/new")" = written || fail "read-write mount did not persist"

# Default blocked paths are hidden without explicit configuration.
run "$root/repo" "$defaultLauncher" -- -c '
    set -eu
    test ! -e /run/secrets
    test ! -e /home/pi-sandbox-check/.ssh
    test ! -e /run/user
    test ! -e /nix/var/nix/daemon-socket/socket
'

# Repository is writable while git config and hooks stay read-only.
run "$root/repo/sub" "$launcher" -- -c '
    set -eu
    printf change >> /tmp/pi-sandbox-check/repo/README
    git -C /tmp/pi-sandbox-check/repo add README
    git -C /tmp/pi-sandbox-check/repo -c commit.gpgsign=false commit -q -m inside
    if printf bad >> /tmp/pi-sandbox-check/repo/.git/config 2>/dev/null; then exit 1; fi
    if touch /tmp/pi-sandbox-check/repo/.git/hooks/pre-commit 2>/dev/null; then exit 1; fi
    if touch /tmp/pi-sandbox-check/repo/.githooks/new 2>/dev/null; then exit 1; fi
'
git -C "$root/repo" log --oneline | grep -q inside || fail "commit inside sandbox missing"

# Git protection. Every case runs, so one run lists every failing case.
failed_cases=()
run_case() {
    local status
    set +e
    (
        set -e
        "$1"
    ) > "$root/case.out" 2>&1
    status=$?
    set -e
    if ((status != 0)); then
        printf 'FAIL %s\n' "$1"
        cat "$root/case.out"
        failed_cases+=("$1")
    fi
}

new_repo() {
    local dir=$1
    git init -q "$dir"
    git -C "$dir" config user.email check@example.invalid
    git -C "$dir" config user.name Check
    git -C "$dir" config commit.gpgsign false
    printf 'tracked\n' > "$dir/README"
    git -C "$dir" add README
    git -C "$dir" commit -q -m init
}

expect_refusal() {
    local message=$1
    shift
    expect_fail "$@"
    grep -qF -- "$message" "$root/fail.out" || {
        cat "$root/fail.out"
        return 1
    }
}

# Runs a script with `bash -e` inside the sandbox, starting in the given folder.
# Extra arguments before the folder go to the launcher.
inside() {
    local script=${*: -1} dir=${*: -2:1}
    run "$dir" "$launcher" "${@:1:$#-2}" -- -c "set -e
        denied() { if (eval \"\$1\") 2>/dev/null; then echo \"allowed: \$1\"; exit 1; fi; }
        $script"
}

case_git_dir_cannot_be_renamed() {
    local repo=$root/cases/rename
    new_repo "$repo"
    inside "$repo" '
        denied "mv .git .git.old"
        printf change >> README
        git commit -qam inside
    '
}

case_commondir_cannot_redirect_git() {
    local repo=$root/cases/commondir
    new_repo "$repo"
    inside "$repo" '
        denied "printf ../evil > .git/commondir"
        denied "rm .git/commondir"
    '
    test "$(cat "$repo/.git/commondir")" = "$repo/.git" ||
        fail "commondir must name git directory by absolute path"
    git -C "$repo" commit -q --allow-empty -m host
}

case_dot_commondir_is_repaired() {
    local repo=$root/cases/commondir-dot
    new_repo "$repo"
    printf '.\n' > "$repo/.git/commondir"
    inside "$repo" '
        denied "printf ../evil > .git/commondir"
        denied "rm .git/commondir"
    '
    test "$(cat "$repo/.git/commondir")" = "$repo/.git" ||
        fail "stale dot commondir must be rewritten to absolute path"
}

case_writable_current_repository_stays_protected() {
    local repo=$root/cases/rw-current
    new_repo "$repo"
    inside -w "$repo" "$repo" '
        denied "printf bad >> .git/config"
        denied "touch .git/hooks/pre-commit"
    '
}

case_writable_other_repository_is_protected() {
    local repo=$root/cases/rw-main other=$root/cases/rw-other
    new_repo "$repo"
    new_repo "$other"
    inside -w "$other" "$repo" "
        cd $other
        denied 'printf bad >> .git/config'
        denied 'touch .git/hooks/pre-commit'
        denied 'mv .git .git.old'
        git commit -q --allow-empty -m inside
    "
}

case_writable_git_subdirectory_is_protected() {
    local repo=$root/cases/rw-gitdir
    new_repo "$repo"
    inside -w "$repo/.git" "$repo" '
        denied "printf bad >> .git/config"
        denied "touch .git/hooks/pre-commit"
    '
}

case_folder_containing_repositories_is_refused() {
    local parent=$root/cases/parent plain=$root/cases/plain
    mkdir -p "$parent" "$plain"
    new_repo "$parent/child"
    expect_refusal "contains a git repository" run "$parent" "$launcher" -- -c true
    expect_refusal "contains a git repository" run "$plain" "$launcher" -w "$parent" -- -c true
}

case_configured_path_repositories_are_protected() {
    local repo=$root/cases/configured nested=$root/rw/nested bare=$root/rw/bare.git
    new_repo "$repo"
    new_repo "$nested"
    git init -q --bare "$bare"
    inside "$repo" "
        denied 'printf bad >> $nested/.git/config'
        denied 'mv $nested ${nested}.old'
        denied 'printf bad >> $bare/config'
        denied 'touch $bare/hooks/pre-commit'
        git -C $nested commit -q --allow-empty -m inside
    "
    test "$(git -C "$bare" rev-parse --is-bare-repository)" = true
}

case_linked_worktree_works_and_is_protected() {
    local main=$root/cases/wt-main tree=$root/cases/wt-tree
    new_repo "$main"
    git -C "$main" worktree add -q "$tree" -b wt
    inside "$tree" "
        printf wt > new-file
        git add new-file
        git commit -qm inside
        denied 'printf \"gitdir: /tmp\" > .git'
        denied 'rm .git'
        denied 'printf bad >> $main/.git/config'
        denied 'touch $main/.git/hooks/pre-commit'
        denied 'printf ../evil > $main/.git/worktrees/wt-tree/commondir'
    "
    git -C "$main" log --oneline wt | grep -q inside
}

case_worktree_of_writable_repository_is_protected() {
    local main=$root/cases/wt-own
    new_repo "$main"
    git -C "$main" worktree add -q "$main/trees/a" -b a
    inside "$main" '
        denied "printf ../evil > .git/worktrees/a/commondir"
        denied "mv .git/worktrees .git/old"
        denied "rm trees/a/.git"
        denied "mv trees trees.old"
    '
}

case_forged_git_pointer_is_refused() {
    local repo=$root/cases/forge-target folder=$root/cases/forged
    new_repo "$repo"
    mkdir -p "$folder"
    printf 'gitdir: %s/.git\n' "$repo" > "$folder/.git"
    expect_refusal "does not point back" run "$folder" "$launcher" -- -c true
}

case_worktree_config_is_protected() {
    local repo=$root/cases/wtconfig
    new_repo "$repo"
    git -C "$repo" config extensions.worktreeConfig true
    inside "$repo" '
        denied "printf bad >> .git/config.worktree"
    '
}

case_submodule_config_and_hooks_are_protected() {
    local super=$root/cases/super lib=$root/cases/lib
    new_repo "$lib"
    new_repo "$super"
    git -C "$super" -c protocol.file.allow=always submodule add -q "$lib" deps/sub
    git -C "$super" commit -qm sub
    git -C "$super/deps/sub" config user.email check@example.invalid
    git -C "$super/deps/sub" config user.name Check
    inside "$super" '
        denied "printf bad >> .git/modules/deps/sub/config"
        denied "touch .git/modules/deps/sub/hooks/pre-commit"
        denied "mv .git/modules .git/old"
        denied "mv .git/modules/deps .git/modules/old"
        denied "printf \"gitdir: /tmp\" > deps/sub/.git"
        denied "mv deps old"
    '
    inside "$super/deps/sub" '
        git commit -q --allow-empty -m inside
        denied "rm .git"
        denied "printf bad >> \"$(git rev-parse --git-common-dir)/config\""
    '
}

case_hooks_path_parents_cannot_be_renamed() {
    local repo=$root/cases/hookspath
    new_repo "$repo"
    mkdir -p "$repo/tools/hooks"
    git -C "$repo" config core.hooksPath tools/hooks
    inside "$repo" '
        denied "touch tools/hooks/pre-commit"
        denied "mv tools tools.old"
    '
}

case_missing_hooks_path_cannot_be_created() {
    local repo=$root/cases/hooks-missing
    new_repo "$repo"
    git -C "$repo" config core.hooksPath missing/hooks
    inside "$repo" '
        denied "touch missing/hooks/pre-commit"
        denied "mv missing old"
    '
    test -d "$repo/missing/hooks"
}

case_symlinked_hooks_are_refused() {
    local repo=$root/cases/hooks-link
    new_repo "$repo"
    mkdir -p "$repo/scripts"
    ln -s scripts "$repo/hooks-link"
    git -C "$repo" config core.hooksPath hooks-link
    expect_refusal "symlink" run "$repo" "$launcher" -- -c true
    git -C "$repo" config --unset core.hooksPath
    rm -rf "$repo/.git/hooks"
    ln -s ../scripts "$repo/.git/hooks"
    expect_refusal "symlink" run "$repo" "$launcher" -- -c true
}

case_included_config_is_protected() {
    local repo=$root/cases/include
    new_repo "$repo"
    printf '[core]\n' > "$repo/shared.gitconfig"
    git -C "$repo" config include.path ../shared.gitconfig
    inside "$repo" '
        denied "printf bad >> shared.gitconfig"
        denied "rm shared.gitconfig"
    '
}

case_nested_repository_is_protected() {
    local repo=$root/cases/nested
    new_repo "$repo"
    new_repo "$repo/vendor/lib"
    inside "$repo" '
        denied "printf bad >> vendor/lib/.git/config"
        denied "mv vendor old"
        denied "mv vendor/lib vendor/old"
        git -C vendor/lib commit -q --allow-empty -m inside
    '
}

case_blocked_paths_add_to_defaults() {
    local repo=$root/cases/blocked
    new_repo "$repo"
    expect_refusal "exposes blocked path" run "$repo" "$launcher" -w /home/pi-sandbox-check/.gnupg -- -c true
    expect_refusal "exposes blocked path" run "$repo" "$launcher" -w "$root/blocked" -- -c true
}

# The configured path is a symlink, so a descriptor left open on the host file
# is distinguishable from the sandbox copy.
mkdir -p "$root/secrets"
printf 'original' > "$root/secrets/host-auth.json"
ln -s host-auth.json "$root/secrets/auth.json"

case_throwaway_file_is_writable_and_discarded() {
    local repo=$root/cases/throwaway
    new_repo "$repo"
    run "$repo" "$copyLauncher" -- -c '
        set -e
        auth=/tmp/pi-sandbox-check/secrets/auth.json
        test ! -L "$auth"
        test "$(cat "$auth")" = original
        test "$(stat -c %a "$auth")" = 600
        for descriptor in /proc/[0-9]*/fd/*; do
            case $(readlink "$descriptor" || true) in *host-auth.json*) exit 1 ;; esac
        done
        printf rewritten > "$auth"
        mkdir "$auth.lock"
        printf replaced > "$auth.tmp"
        mv "$auth.tmp" "$auth"
        test "$(cat "$auth")" = replaced
        test ! -e /tmp/pi-sandbox-check/secrets/missing.json
    '
    test "$(cat "$root/secrets/host-auth.json")" = original
    test -L "$root/secrets/auth.json"
    test ! -e "$root/secrets/auth.json.lock"
}

case_throwaway_file_under_a_mount_or_blocked_path_is_refused() {
    local repo=$root/cases/throwaway-refused
    new_repo "$repo"
    expect_refusal "overlaps mount" run "$root/secrets" "$copyLauncher" -- -c true
    expect_refusal "overlaps mount" run "$repo" "$copyLauncher" -w "$root/secrets" -- -c true
    expect_refusal "exposes blocked path" run "$repo" "$blockedCopyLauncher" -- -c true
}

cases_run=0
while read -r _ _ name; do
    [[ $name == case_* ]] || continue
    run_case "$name"
    cases_run=$((cases_run + 1))
done < <(declare -F)
((cases_run > 0)) || fail "no git protection case ran"
((${#failed_cases[@]} == 0)) || fail "${failed_cases[*]}"

# Network isolation: no host interfaces without proxy.
run "$root/repo" "$launcher" -- -c '
    set -eu
    test "$(tail -n +3 /proc/net/dev | cut -d: -f1 | tr -d " ")" = lo
    test -z "${HTTP_PROXY:-}"
'

# Proxy wiring forwards sandbox loopback to the configured egress socket.
cat > "$root/proxy-handler" <<'HANDLER'
#!/bin/sh
printf 'HTTP/1.0 200 OK\r\n\r\nproxy-ok\n'
HANDLER
chmod +x "$root/proxy-handler"
socat UNIX-LISTEN:"$root/proxy.sock",reuseaddr,fork EXEC:"$root/proxy-handler" &
proxy_pid=$!
cleanup() {
    kill "$proxy_pid" 2>/dev/null || true
    wait "$proxy_pid" 2>/dev/null || true
}
trap cleanup EXIT
for _ in $(seq 1 100); do
    [[ -S "$root/proxy.sock" ]] && break
    sleep 0.02
done
[[ -S "$root/proxy.sock" ]] || fail "proxy socket was not created"

run "$root/repo" "$proxyLauncher" -- -c '
    set -eu
    test "$HTTP_PROXY" = http://127.0.0.1:18080
    test "$HTTPS_PROXY" = http://127.0.0.1:18080
    for _ in $(seq 1 100); do
        if exec 3<>/dev/tcp/127.0.0.1/18080 2>/dev/null; then break; fi
        sleep 0.02
    done
    printf "GET / HTTP/1.0\r\n\r\n" >&3
    response=$(cat <&3)
    exec 3>&-
    case "$response" in *proxy-ok*) ;; *) exit 1 ;; esac
'

printf 'pi-sandbox checks passed\n' > "$out"
