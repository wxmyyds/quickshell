#!/usr/bin/env bash
# Black-box registry and generation contract: only inspect JSON responses and
# resulting files. No source/layout assertions; all writes and hooks are isolated.
# Literal path and hook syntax is deliberately passed to the implementation.
# shellcheck disable=SC2016,SC2088
set -euo pipefail
repo_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
command -v jq >/dev/null || exit 77
# The native engine is injected by CTest; skip when it is unavailable.
if [[ -z "${CLAVIS_MCU_BIN:-}" || ! -x "${CLAVIS_MCU_BIN:-}" ]]; then exit 77; fi
test_root=$(mktemp -d)
trap 'rm -rf -- "$test_root"' EXIT
export HOME="$test_root/home with spaces"
export XDG_CONFIG_HOME="$HOME/config"
export CLAVIS_CONFIG_HOME="$XDG_CONFIG_HOME/clavis"
export CLAVIS_RUNTIME_HOME="$test_root/runtime"
export CLAVIS_GENERATED_HOME="$test_root/generated"
mkdir -p "$HOME" "$test_root/bin"
# Builtin hooks must not signal applications in the developer's session.
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "$HOME/signals"\n' > "$test_root/bin/pkill"
chmod +x "$test_root/bin/pkill"
export PATH="$test_root/bin:$PATH"
manager="$repo_root/scripts/theme/manage_theme_templates.sh"
generator="$repo_root/scripts/theme/generate_theme_colors.sh"
manage() { bash "$manager" "$@"; }
generate() { bash "$generator" --color '#6750a4' "$@"; }
colors_exist() { test -s "$CLAVIS_GENERATED_HOME/clavis/colors-light.json" && test -s "$CLAVIS_GENERATED_HOME/clavis/colors-dark.json"; }
assert() { if ! "$@"; then printf 'Assertion failed: %s\n' "$*" >&2; exit 1; fi; }
reject() {
    if manage "$@" > "$test_root/rejected.json"; then
        printf 'Expected rejection: %s\n' "$*" >&2; exit 1
    fi
    jq -e '.schemaVersion == 1 and .ok == false and (.error | length > 0)' "$test_root/rejected.json" >/dev/null
}

manage list > "$test_root/list.json"
jq -e '.errors == [] and ([.templates[] | select(.origin == "builtin")] | length > 1) and all(.templates[]; .valid)' "$test_root/list.json" >/dev/null
assert test ! -e "$CLAVIS_CONFIG_HOME/themes"
generate > "$test_root/generated.jsonl"
assert colors_exist
assert test -s "$HOME/.config/kitty/current-theme.conf"
assert test -s "$HOME/signals"
assert test ! -e "$CLAVIS_CONFIG_HOME/themes"

printf 'background = {{colors.primary.default.hex}}\n' > "$test_root/ghostty.conf"
hook='printf "hook ran\n" >> "$HOME/hook-ran"'
manage validate ghostty "$test_root/ghostty.conf" '~/ghostty/Clavis' "$hook" > /dev/null
assert test ! -e "$CLAVIS_CONFIG_HOME/themes"
assert test ! -e "$HOME/hook-ran"
manage add ghostty "$test_root/ghostty.conf" '~/ghostty/Clavis' "$hook" > /dev/null
assert cmp "$test_root/ghostty.conf" "$CLAVIS_CONFIG_HOME/themes/templates/ghostty.conf"
manage list | jq -e '.templates[] | select(.id == "ghostty") | .origin == "user" and .valid and .hasPostHook' >/dev/null
assert test ! -e "$HOME/ghostty/Clavis"
generate > /dev/null
assert test ! -e "$HOME/hook-ran"
assert test ! -e "$HOME/ghostty/Clavis"
generate --templates ghostty > /dev/null
assert test -s "$HOME/ghostty/Clavis"
assert test -s "$HOME/hook-ran"
cp "$HOME/ghostty/Clavis" "$test_root/retained"
generate --templates '' --mode light --scheme scheme-expressive > /dev/null
assert cmp "$HOME/ghostty/Clavis" "$test_root/retained"
# One generation always writes both mode palettes from the same seed; the two
# files differ (light/dark) and the script ignores --mode for the core pair.
assert colors_exist
assert test "$(jq -r '.primary' "$CLAVIS_GENERATED_HOME/clavis/colors-light.json")" \
    != "$(jq -r '.primary' "$CLAVIS_GENERATED_HOME/clavis/colors-dark.json")"
cp "$CLAVIS_GENERATED_HOME/clavis/colors-light.json" "$test_root/light-a"
cp "$CLAVIS_GENERATED_HOME/clavis/colors-dark.json" "$test_root/dark-a"
# Re-running with the same seed/scheme and a different active mode rewrites
# both files identically: --mode/CLAVIS_THEME_MODE only affects external
# templates, never the core pair.
CLAVIS_THEME_MODE=light generate --templates '' --scheme scheme-expressive > /dev/null
assert cmp "$CLAVIS_GENERATED_HOME/clavis/colors-light.json" "$test_root/light-a"
assert cmp "$CLAVIS_GENERATED_HOME/clavis/colors-dark.json" "$test_root/dark-a"

reject add kitty "$test_root/ghostty.conf" '~/another' ''
reject add ghostty "$test_root/ghostty.conf" '~/another' ''
reject add quickshell "$test_root/ghostty.conf" '~/another' ''
reject add '../escape' "$test_root/ghostty.conf" '~/another' ''
reject add injection "$test_root/ghostty.conf" '$(touch /tmp/clavis-should-not-exist)' ''
reject add injection "$test_root/ghostty.conf" '$OTHER/target' ''
reject add directory "$test_root" '~/another' ''

# Explicit mode takes precedence over the environment. The rendered template
# must use the active core palette, including when the seed comes from an image.
manage add editor-test "$test_root/ghostty.conf" '~/editor-test' 'echo ran >> "$HOME/editor-hooks"' > /dev/null
CLAVIS_THEME_MODE=dark bash "$generator" --image "$repo_root/assets/images/dino.png" \
    --templates editor-test,editor-test --mode light > /dev/null
assert test "$(<"$HOME/editor-test")" = "background = $(jq -r '.primary' "$test_root/generated/clavis/colors-light.json")"
assert test "$(wc -l < "$HOME/editor-hooks")" -eq 1
manage remove editor-test > /dev/null

# Dotted IDs are emitted as one quoted TOML key, not a nested table.
manage add editor.custom "$test_root/ghostty.conf" '$HOME/editor/theme' '' > /dev/null
generate --templates editor.custom > /dev/null
assert test -s "$HOME/editor/theme"

cat >> "$CLAVIS_CONFIG_HOME/themes/config.toml" <<'TOML'
[templates.missing]
input_path = "templates/not-found"
output_path = "~/missing/theme"
TOML
manage list | jq -e '.templates[] | select(.id == "missing") | .valid == false and (.error | length > 0)' >/dev/null
# A fresh process sees a manually added registration immediately.
cat >> "$CLAVIS_CONFIG_HOME/themes/config.toml" <<'TOML'
[templates.manual]
input_path = "templates/ghostty.conf"
output_path = "~/manual/theme"
TOML
manage list | jq -e '.templates[] | select(.id == "manual") | .valid and .origin == "user"' >/dev/null

printf '{{this.is.not.a.valid.template.expression\n' > "$test_root/broken.conf"
manage add broken "$test_root/broken.conf" '~/broken/theme' '' > /dev/null
if generate --templates broken,editor.custom --mode dark > "$test_root/failure.jsonl" 2> "$test_root/failure.log"; then
    printf 'Expected external generation failure\n' >&2; exit 1
else
    assert test "$?" -eq 3
fi
jq -se 'any(.[]; .event == "core-ready") and any(.[]; .event == "external-error" and .id == "broken") and .[-1].event == "finished"' "$test_root/failure.jsonl" >/dev/null
assert colors_exist
assert test -s "$HOME/editor/theme"

# Unsupported syntax cannot silently become an active template.
cp "$CLAVIS_CONFIG_HOME/themes/config.toml" "$test_root/before"
cat >> "$CLAVIS_CONFIG_HOME/themes/config.toml" <<'TOML'
[templates.inline]
foo = { input_path = "templates/ghostty.conf", output_path = "~/bad" }
TOML
manage list | jq -e '(.errors | length > 0) and any(.templates[]; .id == "inline" and .valid == false)' >/dev/null
cp "$CLAVIS_CONFIG_HOME/themes/config.toml" "$test_root/invalid"
reject add cannot-add "$test_root/ghostty.conf" '~/another' ''
assert cmp "$CLAVIS_CONFIG_HOME/themes/config.toml" "$test_root/invalid"
cp "$test_root/before" "$CLAVIS_CONFIG_HOME/themes/config.toml"

manage remove manual > /dev/null
manage remove ghostty > /dev/null
assert test ! -e "$CLAVIS_CONFIG_HOME/themes/templates/ghostty.conf"
assert cmp "$HOME/ghostty/Clavis" "$test_root/retained"
manage list | jq -e 'all(.templates[]; .id != "ghostty" and .id != "manual")' >/dev/null
reject remove kitty
# An installed-style shell root locates its own package resources, independent
# of the source checkout. This does not install anything on the host.
installed="$test_root/package/etc/xdg/quickshell/clavis"
mkdir -p "$installed/scripts"
cp -R "$repo_root/scripts/lib" "$repo_root/scripts/theme" "$installed/scripts/"
cp -R "$repo_root/themes" "$installed/themes"
bash "$installed/scripts/theme/manage_theme_templates.sh" list | jq -e --arg prefix "$installed/themes/" 'all(.templates[] | select(.origin == "builtin"); .inputPath | startswith($prefix))' >/dev/null
bash "$installed/scripts/theme/generate_theme_colors.sh" --color '#aabbcc' --templates '' > /dev/null
assert colors_exist

# Arbitrary newly registered IDs scale without app-specific code paths.
for number in $(seq 1 100); do
    printf '\n[templates.application-%s]\ninput_path = "%s"\noutput_path = "~/application-%s/theme"\n' "$number" "$test_root/ghostty.conf" "$number" >> "$CLAVIS_CONFIG_HOME/themes/config.toml"
done
manage list | jq -e '[.templates[] | select(.id | startswith("application-"))] | length == 100 and all(.[]; .valid)' >/dev/null
generate --templates application-100 > /dev/null
assert test -s "$HOME/application-100/theme"
bash "$generator" --image "$repo_root/assets/images/dino.png" --templates '' > /dev/null
assert colors_exist

# A registration with no input can still be removed without touching output.
cat >> "$CLAVIS_CONFIG_HOME/themes/config.toml" <<'TOML'
[templates.no-input]
output_path = "~/keep-this-output"
TOML
printf 'keep' > "$HOME/keep-this-output"
manage remove no-input > /dev/null
assert test -s "$HOME/keep-this-output"

printf 'Theme registry integration passed\n'
