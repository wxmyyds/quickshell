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
"$ctl" file search --root "$tmp" --root "$tmp" --limit 2 '' | jq -e '.complete and (.entries == []) and (.roots | length == 2)'
code=0
"$ctl" file search --limit 51 abc > "$tmp/result" || code=$?
[[ $code == 2 ]]
jq -e '.command == "file.search" and .ok == false and .error.code == "invalid_search"' "$tmp/result"
code=0
"$ctl" file open "$tmp/qs" > "$tmp/result" || code=$?
[[ $code == 5 ]]
jq -e '.error.code == "file_execution_blocked"' "$tmp/result"
