#!/usr/bin/env bash
# Owned only by clavis-cpu-power-access. Never called by the base package.
set -euo pipefail

main() {
    local operation=${1:-} binary current owner
    [[ $# == 1 ]] || return 2
    [[ $operation == enable || $operation == disable ]] || return 2
    [[ $(id -u) == 0 ]] || { printf 'clavis-shell: administrator privileges required\n' >&2; return 1; }
    binary=/usr/lib/clavis/clavis-cpu-power
    if [[ ! -e $binary && ! -L $binary && $operation == disable ]]; then return 0; fi
    [[ -f $binary && $(stat -c %h -- "$binary") == 1 && -x $binary && ! -L $binary && $(readlink -f -- "$binary") == "$binary" ]] || {
        printf 'clavis-shell: refusing missing, indirect or non-executable target: %s\n' "$binary" >&2
        return 1
    }
    # Reject writable files and every writable or non-root-owned parent.
    local path=$binary mode
    while [[ $path != / ]]; do
        owner=$(stat -c '%u' -- "$path")
        mode=$(stat -c '%a' -- "$path")
        if [[ $owner != 0 ]] || (( (8#$mode & 8#022) != 0 )); then
            printf 'clavis-shell: untrusted owner or permissions: %s\n' "$path" >&2
            return 1
        fi
        path=$(dirname -- "$path")
    done
    [[ $(pacman -Qqo -- "$binary") == clavis-shell ]] || {
        printf 'clavis-shell: target is not owned by the clavis-shell package\n' >&2
        return 1
    }
    current=$(getcap -n -- "$binary")
    current=${current#"$binary "}
    if [[ -n $current && $current != cap_dac_read_search=ep ]]; then
        printf 'clavis-shell: existing capabilities preserved for manual review: %s\n' "$current" >&2
        return 1
    fi
    if [[ $operation == enable ]]; then
        [[ -n $current ]] || setcap 'cap_dac_read_search=ep' "$binary"
        current=$(getcap -n -- "$binary")
        [[ $current == "$binary cap_dac_read_search=ep" ]] || {
            printf 'clavis-shell: capability verification failed\n' >&2; return 1;
        }
    elif [[ -n $current ]]; then
        setcap -r "$binary"
    fi
}

main "$@"
