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

is_inside_writable() {
    local path=$1 root
    for root in "${writable[@]}"; do
        [[ $path == "${root%/}"/* ]] && return 0
    done
    return 1
}

is_writable() {
    local path=$1 root
    for root in "${writable[@]}"; do
        [[ $path == "$root" ]] && return 0
    done
    is_inside_writable "$path"
}

# Marks a path read-only and pins each folder above it, because a mount point
# cannot be renamed. A missing path is created on the host to carry the mount.
protect_path() {
    local path=$1 kind=$2 resolved parent root
    resolved=$(readlink -m -- "$path")
    if [[ $resolved != "$path" ]] && { is_writable "$path" || is_writable "$resolved"; }; then
        die "cannot protect $path: it goes through a symlink"
    fi
    for root in "${writable[@]}"; do
        if [[ $root == "$resolved"/* ]]; then
            protected["$root"]=1
        fi
    done
    is_writable "$resolved" || return 0
    if [[ ! -e $resolved ]]; then
        if [[ $kind == dir ]]; then
            mkdir -p -- "$resolved"
        else
            mkdir -p -- "${resolved%/*}"
            : >> "$resolved"
        fi
    fi
    protected["$resolved"]=1
    parent=${resolved%/*}
    while is_inside_writable "$parent"; do
        pins["$parent"]=1
        parent=${parent%/*}
    done
}

protect_includes() {
    local file=$1 entry target status=0
    local entries=()
    [[ -f $file && -z ${seen_includes["$file"]:-} ]] || return 0
    seen_includes["$file"]=1
    mapfile -d '' -t entries < <(git config -f "$file" --type=path -z --get-regexp '^include(if\..*)?\.path$')
    wait $! || status=$?
    ((status <= 1)) || die "cannot read git configuration: $file"
    for entry in "${entries[@]}"; do
        target=${entry#*$'\n'}
        [[ $target == /* ]] || target="${file%/*}/$target"
        target=$(realpath -s -m -- "$target")
        protect_path "$target" file
        protect_includes "$target"
    done
}

protect_worktree_config() {
    local git_dir=$1 common=$2 enabled
    enabled=$(git config -f "$common/config" --type=bool --get extensions.worktreeConfig || true)
    if [[ -e $git_dir/config.worktree || $enabled == true ]]; then
        protect_path "$git_dir/config.worktree" file
        protect_includes "$git_dir/config.worktree"
    fi
}

protect_git_dir() {
    local git_dir=$1 common=$1 target linked
    [[ -z ${seen_git_dirs["$git_dir"]:-} ]] || return 0
    seen_git_dirs["$git_dir"]=1

    if [[ -f $git_dir/commondir ]]; then
        read -r target < "$git_dir/commondir" || true
        [[ $target == /* ]] || target="$git_dir/$target"
        common=$(readlink -m -- "$target")
    fi

    if [[ $common != "$git_dir" ]]; then
        [[ $common == "${git_dir%/worktrees/*}" ]] || die "unexpected commondir in $git_dir"
        protect_path "$git_dir/commondir" file
        protect_path "$git_dir/gitdir" file
        protect_git_dir "$common"
        protect_worktree_config "$git_dir" "$common"
        return 0
    fi

    # Git follows a commondir file in any git directory, so the file must exist
    # to be mounted read-only. An absolute path names this directory itself;
    # libgit2 rejects "." here and cannot open the repository.
    if is_writable "$git_dir/commondir" && [[ ! -L $git_dir/commondir ]]; then
        if [[ ! -e $git_dir/commondir ]] ||
            [[ $common == "$git_dir" && $(<"$git_dir/commondir") != "$git_dir" ]]; then
            printf '%s\n' "$git_dir" > "$git_dir/commondir"
        fi
    fi
    protect_path "$git_dir/commondir" file
    protect_path "$git_dir/config" file
    protect_path "$git_dir/hooks" dir
    protect_includes "$git_dir/config"
    protect_worktree_config "$git_dir" "$git_dir"
    for linked in "$git_dir"/worktrees/*/; do
        protect_git_dir "${linked%/}"
    done
}

# A relative core.hooksPath starts at the work tree, or at a bare repository.
protect_hooks_path() {
    local git_dir=$1 base=$2 value status=0
    value=$(git --git-dir="$git_dir" config --type=path --get core.hooksPath) || status=$?
    ((status <= 1)) || die "cannot read git configuration in $git_dir"
    ((status == 0)) || return 0
    [[ $value == /* ]] || value="$base/$value"
    protect_path "$(realpath -s -m -- "$value")" dir
}

# Handles a .git directory or a .git pointer file.
protect_dot_git() {
    local entry=$1 line target git_dir
    [[ ! -L $entry ]] || die "cannot protect $entry: it is a symlink"
    if [[ -f $entry ]]; then
        protect_path "$entry" file
        read -r line < "$entry" || true
        [[ $line == "gitdir: "* ]] || return 0
        target=${line#gitdir: }
        [[ $target == /* ]] || target="${entry%/*}/$target"
        git_dir=$(readlink -m -- "$target")
        target=$(realpath -s -m -- "$target")
        if [[ $target != "$git_dir" ]] && is_writable "$target"; then
            die "cannot protect $entry: it points through a symlink"
        fi
        if [[ ! -d $git_dir ]]; then
            ! is_writable "$git_dir" || die "$entry points to a missing git directory"
            return 0
        fi
    elif [[ -f $entry/HEAD ]]; then
        git_dir=$entry
    else
        protect_path "$entry" dir
        return 0
    fi
    protect_git_dir "$git_dir"
    protect_hooks_path "$git_dir" "${entry%/*}"
}

# Fills repositories with every .git entry and bare git directory below a path.
find_repositories() {
    local root=$1 path dir
    local found=()
    repositories=()
    [[ -d $root ]] || return 0
    mapfile -d '' -t found < <(find "$root" \
        \( -type d ! -readable ! -user "$(id -u)" -prune \) -o \
        \( \( -name .git -o -name HEAD \) -print0 \))
    wait $! || die "cannot scan $root for git repositories"
    for path in "${found[@]}"; do
        if [[ ${path##*/} == .git ]]; then
            repositories+=("$path")
            continue
        fi
        dir=${path%/HEAD}
        if [[ ${dir##*/} != .git && -f $path && -d $dir/objects && -d $dir/refs ]]; then
            repositories+=("$dir")
        fi
    done
}

protect_repositories() {
    local repository
    find_repositories "$1"
    for repository in "${repositories[@]}"; do
        if [[ ${repository##*/} == .git ]]; then
            protect_dot_git "$repository"
            continue
        fi
        protect_git_dir "$repository"
        if [[ $(git config -f "$repository/config" --type=bool --get core.bare || true) == true ]]; then
            protect_hooks_path "$repository" "$repository"
        fi
    done
}

# A pointer may only bring in a git directory that names this work tree, as
# linked worktrees and submodules do.
points_back() {
    local tree=$1 git_dir=$2 common=$3 back=""
    if [[ $git_dir != "$common" ]]; then
        [[ -f $git_dir/gitdir ]] || return 1
        read -r back < "$git_dir/gitdir" || true
        [[ $back == /* ]] || back="$git_dir/$back"
        [[ $(readlink -m -- "$back") == "$tree/.git" ]]
        return
    fi
    back=$(git config -f "$common/config" --get core.worktree) || return 1
    [[ $back == /* ]] || back="$common/$back"
    [[ $(readlink -m -- "$back") == "$tree" ]]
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
load_lines throwaway_files PI_SANDBOX_THROWAWAY

blocked_paths=()
for blocked in "${blocked_paths_input[@]}"; do
    blocked_paths+=("$(absolute_path "$blocked")")
done

unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR

cwd=$(readlink -m -- "$PWD")
refuse_blocked "working directory" "$cwd"

primary=$cwd
if repo_root=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null); then
    primary=$(readlink -m -- "$repo_root")
    refuse_blocked "repository root" "$primary"
fi

ro_paths=()
for path in "${configured_ro[@]}" "${ro_requested[@]}"; do
    [[ -n $path ]] || continue
    ro_paths+=("$(resolve_mount "read-only path" "$path")")
done

# Paths named at launch; configured paths may hold repositories.
launch_paths=("$primary")
for path in "${rw_requested[@]}"; do
    launch_paths+=("$(resolve_mount "read-write path" "$path")")
done

rw_paths=()
for path in "${configured_rw[@]}"; do
    [[ -n $path ]] || continue
    rw_paths+=("$(resolve_mount "read-write path" "$path")")
done
rw_paths+=("${launch_paths[@]:1}")

writable=("$primary" "${rw_paths[@]}")
declare -A pins=() protected=() seen_git_dirs=() seen_includes=()
repositories=()
shopt -s nullglob dotglob

enclosing_git_dirs=()
enclosing_trees=()
external_git_dirs=()
for root in "${writable[@]}"; do
    dir=$root
    [[ -d $dir ]] || dir=${dir%/*}
    if git_dir=$(git -C "$dir" rev-parse --path-format=absolute --git-dir 2>/dev/null); then
        common=$(git -C "$dir" rev-parse --path-format=absolute --git-common-dir)
        tree=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null || true)
        enclosing_git_dirs+=("$git_dir")
        enclosing_trees+=("$tree")
        if [[ $tree == "$root" && -f $tree/.git ]] && ! is_writable "$common"; then
            points_back "$tree" "$git_dir" "$common" ||
                die "$tree/.git names a git directory that does not point back: $git_dir"
            refuse_blocked "git directory" "$common"
            external_git_dirs+=("$common")
        fi
        continue
    fi
    for path in "${launch_paths[@]}"; do
        [[ $path == "$root" ]] || continue
        find_repositories "$root"
        ((${#repositories[@]} == 0)) ||
            die "$root is not a repository but contains a git repository: ${repositories[0]}"
    done
done
writable+=("${external_git_dirs[@]}")

for index in "${!enclosing_git_dirs[@]}"; do
    git_dir=${enclosing_git_dirs[index]}
    tree=${enclosing_trees[index]}
    protect_git_dir "$git_dir"
    [[ -n $tree ]] || continue
    protect_hooks_path "$git_dir" "$tree"
    if [[ -f $tree/.git ]]; then
        protect_path "$tree/.git" file
    fi
done
for root in "${writable[@]}"; do
    protect_repositories "$root"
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

for path in "${external_git_dirs[@]}" "$primary" "${rw_paths[@]}"; do
    bwrap_args+=(--bind "$path" "$path")
done
# Sorted order mounts a folder before anything below it.
if ((${#pins[@]})); then
    mapfile -d '' -t sorted < <(printf '%s\0' "${!pins[@]}" | LC_ALL=C sort -z)
    for path in "${sorted[@]}"; do
        [[ -n ${protected["$path"]:-} ]] || bwrap_args+=(--bind "$path" "$path")
    done
fi
for path in "${ro_paths[@]}"; do
    bwrap_args+=(--ro-bind "$path" "$path")
done
if ((${#protected[@]})); then
    mapfile -d '' -t sorted < <(printf '%s\0' "${!protected[@]}" | LC_ALL=C sort -z)
    for path in "${sorted[@]}"; do
        bwrap_args+=(--ro-bind "$path" "$path")
    done
fi

# A copy lands in the sandbox's own temporary filesystem, never under a mount.
mounted=(/nix/store /etc "${writable[@]}" "${ro_paths[@]}")
for path in "${throwaway_files[@]}"; do
    [[ -n $path ]] || continue
    destination=$(realpath -s -m -- "$path")
    source_file=$(readlink -m -- "$path")
    refuse_blocked "throwaway file" "$destination"
    refuse_blocked "throwaway file" "$source_file"
    for mount in "${mounted[@]}"; do
        ! path_overlaps "$destination" "$mount" || die "throwaway file $path overlaps mount $mount"
    done
    [[ -e $source_file ]] || continue
    [[ -f $source_file ]] || die "throwaway file is not a regular file: $path"
    exec {descriptor}< "$source_file"
    bwrap_args+=(--perms 0600 --file "$descriptor" "$destination")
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
