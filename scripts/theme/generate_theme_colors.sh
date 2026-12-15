#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=scripts/lib/theme-registry.sh
source "$script_dir/../lib/theme-registry.sh"
theme_registry_init
scheme="scheme-tonal-spot"
spec="2025"
image_path=""
source_color=""
dry_run=false
templates_requested=false
templates_csv=""

usage() {
    printf 'Usage: %s (--image PATH | --color HEX) [--scheme SCHEME] [--spec 2021|2025] [--templates ID,...] [--dry-run]\n' "$0" >&2
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --image)
            [[ $# -ge 2 ]] || { usage; exit 2; }
            image_path=$2
            shift 2
            ;;
        --color)
            [[ $# -ge 2 ]] || { usage; exit 2; }
            source_color=$2
            shift 2
            ;;
        --mode)
            # Mode is no longer authoritative: both light and dark are generated
            # from the same seed. Accepted for CLI compatibility and ignored.
            [[ $# -ge 2 ]] || { usage; exit 2; }
            shift 2
            ;;
        --scheme)
            [[ $# -ge 2 ]] || { usage; exit 2; }
            scheme=$2
            shift 2
            ;;
        --spec)
            [[ $# -ge 2 ]] || { usage; exit 2; }
            spec=$2
            shift 2
            ;;
        --templates)
            [[ $# -ge 2 ]] || { usage; exit 2; }
            templates_requested=true
            templates_csv=$2
            shift 2
            ;;
        --dry-run)
            dry_run=true
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            usage
            exit 2
            ;;
    esac
done

if [[ -n "$image_path" && -n "$source_color" ]] \
    || [[ -z "$image_path" && -z "$source_color" ]]; then
    usage
    exit 2
fi

# The native engine is the sole color source. It ships beside the installed
# shell (usr/lib/clavis/clavis-mcu or shareRoot/bin) or on PATH for a source
# checkout build. CLAVIS_MCU_BIN overrides discovery (tests, custom builds).
find_mcu() {
    local candidate
    for candidate in "${CLAVIS_MCU_BIN:-}" \
        "$script_dir/../../../clavis-mcu" \
        "$CLAVIS_GENERATED_HOME/../../clavis-mcu" \
        "$(command -v clavis-mcu 2>/dev/null || true)"; do
        if [[ -n "$candidate" && -x "$candidate" ]]; then
            printf '%s' "$candidate"
            return 0
        fi
    done
    return 1
}
if ! mcu=$(find_mcu); then
    printf 'clavis-mcu (native Material color engine) is required but was not found; set CLAVIS_MCU_BIN\n' >&2
    exit 1
fi

registry=$(theme_registry_list)
core=$(jq -c '[.templates[] | select(.origin == "builtin" and .id == "quickshell")] | if length == 1 then .[0] else null end' <<< "$registry")
if ! jq -e '. != null and .valid' <<< "$core" >/dev/null; then
    printf 'Missing or invalid internal quickshell template\n' >&2
    exit 1
fi
mkdir -p -- "$CLAVIS_RUNTIME_HOME/temporary"
runtime_dir=$(mktemp -d "$CLAVIS_RUNTIME_HOME/temporary/theme.XXXXXX")
cleanup() { rm -rf -- "$runtime_dir"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' HUP TERM

event() {
    jq -nc --arg event "$1" --arg id "${2:-}" --arg error "${3:-}" '{schemaVersion: 1, event: $event, id: $id, error: ($error | gsub("\u001b\\[[0-9;]*[A-Za-z]"; ""))}'
}

# Core palette: one seed produced by the native MCU engine, expanded into
# independent light and dark JSON files. Switching appearance later just reads
# the matching file; nothing is regenerated or overwritten.
core_output=$(jq -r '.outputPath' <<< "$core")
if [[ "$core_output" == */colors.json ]]; then
    output_prefix="${core_output%/colors.json}/colors"
else
    output_prefix="${core_output%.json}"
fi
if [[ -n "$image_path" ]]; then
    source_args=(--image "$image_path")
else
    source_args=(--color "$source_color")
fi
generate_core() {
    if [[ "$dry_run" == true ]]; then
        printf 'dry-run: %s %s --scheme %s --spec %s --output-prefix %s\n' \
            "$mcu" "${source_args[*]}" "$scheme" "$spec" "$output_prefix"
        return 0
    fi
    mkdir -p -- "$(dirname -- "$output_prefix")" || return
    local event_args=()
    if [[ "$dry_run" == false ]]; then event_args=(--event core-ready); fi
    "$mcu" "${source_args[@]}" --scheme "$scheme" --spec "$spec" \
        --output-prefix "$output_prefix" "${event_args[@]}"
}
if ! generate_core > "$runtime_dir/log" 2>&1; then
    cat -- "$runtime_dir/log" >&2
    event core-error quickshell "$(tail -c 3000 "$runtime_dir/log")"
    exit 1
fi
if [[ "$dry_run" == false ]]; then cat -- "$runtime_dir/log"; fi

external_failed=false
report_external_error() {
    external_failed=true
    event external-error "$1" "$2"
    printf '%s: %s\n' "$1" "$2" >&2
}
registry_error=$(jq -r '.errors | join("; ")' <<< "$registry")
if [[ -n "$registry_error" ]]; then report_external_error registry "$registry_error"; fi
if [[ "$templates_requested" == false ]]; then
    templates_csv=$(jq -r '[.templates[] | select(.origin == "builtin" and .id != "quickshell") | .id] | join(",")' <<< "$registry")
fi
IFS=',' read -r -a requested_templates <<< "$templates_csv"

render_entry() {
    local entry=$1 output mode=$2
    output=$(jq -r '.outputPath' <<< "$entry")
    if [[ "$dry_run" == false ]]; then
        mkdir -p -- "$(dirname -- "$output")" || return
    fi
    local args=("${source_args[@]}" --scheme "$scheme" --spec "$spec" --render-input "$(jq -r '.inputPath' <<< "$entry")")
    if [[ "$dry_run" == true ]]; then
        printf 'dry-run: %s %s --render-output %s\n' "$mcu" "${args[*]}" "$output"
        return 0
    fi
    args+=(--render-output "$output" --mode "$mode")
    "$mcu" "${args[@]}"
}

seen=,
for template_id in "${requested_templates[@]}"; do
    [[ -n "$template_id" && "$template_id" != quickshell ]] || continue
    if [[ "$seen" == *",$template_id,"* ]]; then continue; fi
    seen+="$template_id,"
    entry=$(jq -c --arg id "$template_id" '[.templates[] | select(.id == $id)] | .[0] // null' <<< "$registry")
    if ! jq -e '. != null and .valid' <<< "$entry" >/dev/null; then
        report_external_error "$template_id" "$(jq -r '.error // "Unknown template"' <<< "$entry")"
        continue
    fi
    # External templates render in the active appearance mode.
    active_mode=${CLAVIS_THEME_MODE:-dark}
    [[ "$active_mode" == light ]] || active_mode=dark
    if ! render_entry "$entry" "$active_mode" > "$runtime_dir/log" 2>&1; then
        report_external_error "$template_id" "$(tail -c 3000 "$runtime_dir/log")"
        continue
    fi
    post_hook=$(jq -r '.postHook' <<< "$entry")
    if [[ "$dry_run" == false && -n "$post_hook" ]]; then
        if ! bash -c "$post_hook" > "$runtime_dir/log" 2>&1; then
            report_external_error "$template_id" "$(tail -c 3000 "$runtime_dir/log")"
        fi
    fi
done
event finished
# Exit 3 specifically means core succeeded but external work failed.
if [[ "$external_failed" == true ]]; then exit 3; fi
