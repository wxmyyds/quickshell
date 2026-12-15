#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=scripts/lib/theme-registry.sh
source "$script_dir/../lib/theme-registry.sh"
theme_registry_init
scheme="scheme-tonal-spot"
spec="2025"
active_mode=${CLAVIS_THEME_MODE:-dark}
image_path=""
source_color=""
dry_run=false
templates_requested=false
templates_csv=""

usage() {
    printf 'Usage: %s (--image PATH | --color HEX) [--scheme SCHEME] [--spec 2021|2025] [--mode light|dark] [--templates ID,...] [--dry-run]\n' "$0" >&2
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
            [[ $# -ge 2 ]] || { usage; exit 2; }
            active_mode=$2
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

[[ "$active_mode" == dark || "$active_mode" == light ]] || { usage; exit 2; }
[[ "$spec" == 2021 || "$spec" == 2025 ]] || { usage; exit 2; }

# CMake installs the engine in the binary directory. A build tree can
# explicitly select its binary; never search generated user data for code.
mcu=${CLAVIS_MCU_BIN:-clavis-mcu}
registry=$(theme_registry_list)
mkdir -p -- "$CLAVIS_RUNTIME_HOME/temporary"
runtime_dir=$(mktemp -d "$CLAVIS_RUNTIME_HOME/temporary/theme.XXXXXX")
cleanup() { rm -rf -- "$runtime_dir"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' HUP TERM

event() {
    jq -nc --arg event "$1" --arg id "${2:-}" --arg error "${3:-}" '{schemaVersion: 1, event: $event, id: $id, error: ($error | gsub("\u001b\\[[0-9;]*[A-Za-z]"; ""))}'
}

# The core palette is an engine output, not an external template.
output_prefix="$CLAVIS_GENERATED_HOME/clavis/colors"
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
    "$mcu" "${source_args[@]}" --scheme "$scheme" --spec "$spec" \
        --output-prefix "$output_prefix" --event core-ready
}
if ! generate_core > "$runtime_dir/log" 2>&1; then
    cat -- "$runtime_dir/log" >&2
    event core-error quickshell "$(tail -c 3000 "$runtime_dir/log")"
    exit 1
fi
cat -- "$runtime_dir/log"
external_failed=false
report_external_error() {
    external_failed=true
    event external-error "$1" "$2"
    printf '%s: %s\n' "$1" "$2" >&2
}
registry_error=$(jq -r '.errors | join("; ")' <<< "$registry")
if [[ -n "$registry_error" ]]; then report_external_error registry "$registry_error"; fi
# Resolve IDs once in request order. NUL separation preserves whitespace and
# hook newlines without evaluating registry values as shell syntax.
jq -j --arg requested "$templates_csv" --argjson explicit "$templates_requested" '
    .templates as $entries |
    (if $explicit then ($requested | split(",")) else
        [$entries[] | select(.origin == "builtin") | .id] end) |
    (reduce .[] as $id ([]; if $id == "" or $id == "quickshell" or index($id) != null
        then . else . + [$id] end))[] as $id |
    (first($entries[] | select(.id == $id)) // {}) |
    ($id, (if .valid then "" else (.error // "Unknown template") end),
     .inputPath, .outputPath, .postHook) | (. // ""), "\u0000"
' <<< "$registry" > "$runtime_dir/entries"

# A core-only generation needs no second read. If the seed cannot be read,
# report an external failure rather than decoding the wallpaper a second time.
if [[ -s "$runtime_dir/entries" && "$dry_run" == false && -n "$image_path" ]]; then
    if ! seed=$(jq -er '.source_color | select(test("^#[0-9a-fA-F]{6}$"))' "$output_prefix-$active_mode.json"); then
        report_external_error quickshell "Cannot read source_color from $output_prefix-$active_mode.json"
        event finished
        exit 3
    fi
    source_args=(--color "$seed")
fi

while IFS= read -r -d '' template_id && IFS= read -r -d '' error &&
      IFS= read -r -d '' input && IFS= read -r -d '' output && IFS= read -r -d '' post_hook; do
    if [[ -n "$error" ]]; then
        report_external_error "$template_id" "$error"
        continue
    fi
    if [[ "$dry_run" == true ]]; then
        printf 'dry-run: render %s -> %s (%s)\n' "$input" "$output" "$active_mode"
        continue
    fi
    if ! "$mcu" "${source_args[@]}" --scheme "$scheme" --spec "$spec" --mode "$active_mode" \
        --render-input "$input" --render-output "$output" > "$runtime_dir/log" 2>&1; then
        report_external_error "$template_id" "$(tail -c 3000 "$runtime_dir/log")"
        continue
    fi
    if [[ -n "$post_hook" ]] && ! bash -c "$post_hook" </dev/null > "$runtime_dir/log" 2>&1; then
        report_external_error "$template_id" "$(tail -c 3000 "$runtime_dir/log")"
    fi
done < "$runtime_dir/entries"
event finished
# Exit 3 specifically means core succeeded but external work failed.
if [[ "$external_failed" == true ]]; then exit 3; fi
