#!/usr/bin/env bash
# Machine responses, exact argv boundaries, no evaluation by a shell.
set -euo pipefail
ctl=$1
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_CONFIG_HOME=$tmp/config XDG_DATA_HOME=$tmp/data GIO_USE_VFS=local
export PATH=$tmp:$PATH
printf '%s\n' '#!/usr/bin/env bash' 'printf "%s\0" "$@"' 'exit 17' > "$tmp/qs"
chmod +x "$tmp/qs"
"$ctl" version --json | jq -e '.schemaVersion == 1 and .ok and .name == "clavis-shell" and (.version | length > 0)'
forward() {
    local code=0
    "$ctl" "$@" > "$tmp/result" || code=$?
    [[ $code == 17 ]]
    cmp "$tmp/expected" "$tmp/result"
}
printf '%s\0' -c clavis ipc call sidebar open 'a b' '' "\$(false)" '--json' > "$tmp/expected"
forward ipc call sidebar open 'a b' '' "\$(false)" '--json'
printf '%s\0' -c clavis -n -d --log-rules 'a=b; c=d' > "$tmp/expected"
forward shell --daemon --log-rules 'a=b; c=d'

# Screen recording belongs to the Shell. The same installation still offers audio recording.
export XDG_RUNTIME_DIR=$tmp
for program in "$ctl" "${ctl%/*}/clavis-recording"; do
    code=0
    "$program" record status --json > "$tmp/result" || code=$?
    if [[ $code != 2 ]]; then
        printf 'Expected %s to reject record, got: ' "$program" >&2
        head -n 1 "$tmp/result" >&2
        exit 1
    fi
    jq -e '.ok == false and .error.code == "usage_error"' "$tmp/result"
    "$program" audio status --json | jq -e '.ok and .command == "audio.status" and .state == "idle"'
done
# The public audio program must not interpret redirected input as Shell capture requests.
code=0
"${ctl%/*}/clavis-recording" > "$tmp/result" <<<'{"schemaVersion":1,"action":"status","arguments":[]}' || code=$?
if [[ $code != 2 || -e $tmp/key/record.lock ]]; then
    printf 'Public recorder accepted a screen request from stdin: ' >&2
    head -n 1 "$tmp/result" >&2
    exit 1
fi
code=0
"$ctl" doctor --json > "$tmp/result" || code=$?
[[ $code == 0 || $code == 3 ]]
jq -e '.command == "doctor" and (.commands | has("slurp") | not) and
       (.features["record-region"] == .features.record)' "$tmp/result"

"$ctl" file search --root "$tmp" --root "$tmp" --limit 2 '' | jq -e '.complete and (.entries == []) and (.roots | length == 2)'
code=0
"$ctl" file search --limit 51 abc > "$tmp/result" || code=$?
[[ $code == 2 ]]
jq -e '.command == "file.search" and .ok == false and .error.code == "invalid_search"' "$tmp/result"
code=0
"$ctl" file open "$tmp/qs" > "$tmp/result" || code=$?
[[ $code == 5 ]]
jq -e '.error.code == "file_execution_blocked"' "$tmp/result"
