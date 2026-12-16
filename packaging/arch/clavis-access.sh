#!/usr/bin/env bash
# Administrative opt-in only. Never executed by the desktop process.
set -euo pipefail
export PATH=/usr/bin
umask 022
rule=71-clavis-keyboard-leds.rules
template=/usr/share/clavis/$rule
link=/etc/udev/rules.d/$rule
marker=/etc/clavis-cpu-power.enabled

die() { printf 'clavis-access: %s\n' "$*" >&2; exit 1; }

keyboard() {
    local operation=$1 dir
    if [[ -L $link && $(readlink -- "$link") == "$template" ]]; then
        if [[ $operation == disable ]]; then rm -- "$link"; fi
        return 0
    fi
    if [[ $operation == disable ]]; then return 0; fi
    for dir in /etc /run /usr/local/lib /usr/lib; do
        [[ ! -e $dir/udev/rules.d/$rule && ! -L $dir/udev/rules.d/$rule ]] ||
            die "Existing rule preserved: $dir/udev/rules.d/$rule"
    done
    [[ -f $template && ! -L $template && $(pacman -Qqo -- "$template") == clavis-shell ]] ||
        die 'Missing or untrusted keyboard rule template'
    mkdir -p /etc/udev/rules.d
    ln -sT -- "$template" "$link"
}

power() {
    local operation=$1 binary current owner authorized=false
    if [[ -e $marker || -L $marker ]]; then
        [[ -f $marker && ! -L $marker && $(stat -c '%u:%a:%h' -- "$marker") == 0:644:1 &&
            $(<"$marker") == clavis-shell:power:v1 ]] || die "Unrecognized policy preserved: $marker"
        authorized=true
    elif [[ $operation != enable ]]; then
        return 0
    fi
    binary=/usr/lib/clavis/clavis-cpu-power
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
    if [[ $operation == disable ]]; then
        if [[ -n $current ]]; then setcap -r "$binary"; fi
        rm -- "$marker"
        return 0
    fi
    if ! $authorized && [[ -n $current ]]; then die 'Existing administrator capability preserved'; fi
    if [[ -z $current ]]; then setcap cap_dac_read_search=ep "$binary"; fi
    if [[ $(getcap -n -- "$binary") != "$binary cap_dac_read_search=ep" ]]; then
        if [[ -z $current ]]; then setcap -r "$binary"; fi
        die 'Capability verification failed'
    fi
    if ! $authorized; then
        if ! (set -C; printf 'clavis-shell:power:v1\n' > "$marker"); then
            setcap -r "$binary"
            die 'Could not save CPU power opt-in'
        fi
    fi
}

[[ $# == 2 ]] || die 'Usage: clavis-access keyboard|power enable|disable'
[[ $EUID == 0 ]] || die 'Administrator privileges required'
case $1:$2 in
    keyboard:enable|keyboard:disable) keyboard "$2" ;;
    power:enable|power:disable|power:restore) power "$2" ;;
    *) die 'Usage: clavis-access keyboard|power enable|disable' ;;
esac
