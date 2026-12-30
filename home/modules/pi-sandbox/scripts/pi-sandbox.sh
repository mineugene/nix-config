#!/usr/bin/env bash
# This script requires Bash.
# shellcheck disable=SC2016,SC2034,SC2154

die() {
    printf 'pi-sandbox: %s\n' "$*" >&2
    exit 1
}

load_lines() {
    local -n target=$1
    local data=${!2:-}
    target=()
    if [[ -n $data ]]; then
        mapfile -t target <<< "$data"
    fi
}

path_overlaps() {
    local requested=$1 blocked=$2
    [[ $requested == / ]] && return 0
    case "$requested" in "$blocked" | "$blocked"/*) return 0 ;; esac
    case "$blocked" in "$requested" | "$requested"/*) return 0 ;; esac
    return 1
}

absolute_path() {
    local path=$1
    if [[ $path != /* ]]; then
        path="$PWD/$path"
    fi
    readlink -m -- "$path"
}

refuse_blocked() {
    local label=$1 path=$2 blocked
    for blocked in "${blocked_paths[@]}"; do
        if path_overlaps "$path" "$blocked"; then
            die "$label $path exposes blocked path $blocked"
        fi
    done
}

resolve_mount() {
    local label=$1 path=$2 resolved
    resolved=$(absolute_path "$path")
    refuse_blocked "$label" "$resolved"
    if [[ ! -e $resolved ]]; then
        die "$label does not exist: $path"
    fi
    printf '%s\n' "$resolved"
}

protect_read_only() {
    local path=$1
    if [[ -e $path ]]; then
        bwrap_args+=(--ro-bind "$path" "$path")
    else
        bwrap_args+=(--ro-bind /dev/null "$path")
    fi
}

rw_requested=()
ro_requested=()
while (($#)); do
    case "$1" in
    --)
        shift
        break
        ;;
    -w | -r)
        (($# >= 2)) || die "$1 requires a path"
        if [[ $1 == -w ]]; then
            rw_requested+=("$2")
        else
            ro_requested+=("$2")
        fi
        shift 2
        ;;
    *)
        die "unknown argument before --: $1"
        ;;
    esac
done
user_args=("$@")

load_lines cfg_command PI_SANDBOX_COMMAND
((${#cfg_command[@]})) || die "command must not be empty"
load_lines configured_ro PI_SANDBOX_READ_ONLY
load_lines configured_rw PI_SANDBOX_READ_WRITE
load_lines blocked_paths_input PI_SANDBOX_BLOCKED
load_lines pass_through PI_SANDBOX_PASS_THROUGH

blocked_paths=()
for blocked in "${blocked_paths_input[@]}"; do
    blocked_paths+=("$(absolute_path "$blocked")")
done

cwd=$(readlink -m -- "$PWD")
refuse_blocked "working directory" "$cwd"

repo_root=""
git_common=""
if repo_root_raw=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null); then
    repo_root=$(readlink -m -- "$repo_root_raw")
    refuse_blocked "repository root" "$repo_root"
    git_common=$(git -C "$cwd" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)
fi

ro_paths=()
for path in "${configured_ro[@]}" "${ro_requested[@]}"; do
    [[ -n $path ]] || continue
    ro_paths+=("$(resolve_mount "read-only path" "$path")")
done

rw_paths=()
for path in "${configured_rw[@]}" "${rw_requested[@]}"; do
    [[ -n $path ]] || continue
    rw_paths+=("$(resolve_mount "read-write path" "$path")")
done

bwrap_args=(
    --unshare-all
    --die-with-parent
    --new-session
    --clearenv
    --proc /proc
    --dev /dev
    --tmpfs /tmp
    --tmpfs /run
    --ro-bind /nix/store /nix/store
)

for path in /etc/passwd /etc/group /etc/ssl /etc/ca-certificates /etc/resolv.conf /etc/hosts /etc/localtime; do
    if [[ -e $path ]]; then
        bwrap_args+=(--ro-bind "$path" "$path")
    fi
done

if [[ -n $repo_root ]]; then
    bwrap_args+=(--bind "$repo_root" "$repo_root")
    [[ -n $git_common ]] || git_common="$repo_root/.git"
    protect_read_only "$git_common/config"
    protect_read_only "$git_common/hooks"
    hooks_path=$(git -C "$cwd" config --get core.hooksPath 2>/dev/null || true)
    if [[ -n $hooks_path ]]; then
        if [[ $hooks_path != /* ]]; then
            hooks_path="$repo_root/$hooks_path"
        fi
        hooks_path=$(readlink -m -- "$hooks_path")
        if [[ $hooks_path == "$repo_root"/* ]]; then
            protect_read_only "$hooks_path"
        fi
    fi
else
    bwrap_args+=(--bind "$cwd" "$cwd")
fi

for path in "${rw_paths[@]}"; do
    bwrap_args+=(--bind "$path" "$path")
done
for path in "${ro_paths[@]}"; do
    bwrap_args+=(--ro-bind "$path" "$path")
done

proxy_socket=${PI_SANDBOX_PROXY_SOCKET:-}
if [[ -n $proxy_socket ]]; then
    proxy_socket=$(readlink -m -- "$proxy_socket")
    [[ -S $proxy_socket ]] || die "proxy socket not found: $proxy_socket"
    bwrap_args+=(
        --dir /run/pi-sandbox
        --bind "$proxy_socket" /run/pi-sandbox/proxy.sock
    )
fi

inside_path=${PI_SANDBOX_PACKAGES_PATH:-}
IFS=: read -r -a host_path_entries <<< "${PATH:-}"
for entry in "${host_path_entries[@]}"; do
    [[ -n $entry && $entry == /nix/store/* ]] || continue
    case ":$inside_path:" in
    *":$entry:"*) ;;
    *) inside_path="${inside_path:+$inside_path:}$entry" ;;
    esac
done

bwrap_args+=(--setenv PATH "$inside_path")
bwrap_args+=(--setenv HOME "$HOME")

for name in "${pass_through[@]}"; do
    [[ -n $name && -n ${!name+x} ]] || continue
    bwrap_args+=(--setenv "$name" "${!name}")
done

env_set=${PI_SANDBOX_ENV_SET:-}
if [[ -n $env_set ]]; then
    while IFS=$'\t' read -r key value; do
        [[ -n $key ]] || continue
        bwrap_args+=(--setenv "$key" "$value")
    done <<< "$env_set"
fi

if [[ -n $proxy_socket ]]; then
    proxy_url="http://127.0.0.1:${PI_SANDBOX_PROXY_PORT}"
    bwrap_args+=(
        --setenv HTTP_PROXY "$proxy_url"
        --setenv HTTPS_PROXY "$proxy_url"
        --setenv http_proxy "$proxy_url"
        --setenv https_proxy "$proxy_url"
    )
    bwrap_args+=(
        "$PI_SANDBOX_SHELL" -c '
            socat_bin=$1
            port=$2
            shift 2
            "$socat_bin" TCP-LISTEN:"$port",bind=127.0.0.1,reuseaddr,fork UNIX-CONNECT:/run/pi-sandbox/proxy.sock &
            exec "$@"
        ' pi-sandbox "$PI_SANDBOX_SOCAT" "$PI_SANDBOX_PROXY_PORT" "${cfg_command[@]}" "${user_args[@]}"
    )
else
    bwrap_args+=("${cfg_command[@]}" "${user_args[@]}")
fi

exec bwrap "${bwrap_args[@]}"
