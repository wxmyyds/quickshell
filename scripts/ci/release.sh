#!/usr/bin/env bash
# Create and verify the release artifacts shared by Check, Release and makepkg.
set -euo pipefail
shopt -s inherit_errexit nullglob
export LC_ALL=C
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)
manifest=$root/packaging/dependencies.json

die() { printf 'release: %s\n' "$*" >&2; exit 1; }
sha256() { sha256sum < "$1" | cut -d ' ' -f1; }

jq -e '
    def component: test("^[a-zA-Z0-9_.+-]+$") and . != "." and . != "..";
    def relative: length > 0 and (split("/") | all(.[]; component));
    (.name | component) and (.versionFile | relative) and
    all(.sourceRoots[]?; relative) and
    all(.resources[]?; (.destination | relative) and (.sha256 | test("^[a-f0-9]{64}$"))
        and (.directories | length > 0 and all(.[]; component))) and
    all((.build[], .check[], .ci[], (.packages[] | .runtime[], .optional[]));
        .package | test("^[a-zA-Z0-9@._+:-]+([<>=]+[a-zA-Z0-9._+:-]+)?$"))
' "$manifest" >/dev/null || die 'Invalid package manifest'
name=$(jq -er .name "$manifest")
version_file=$(jq -er .versionFile "$manifest")

valid_version() {
    local pattern='^([1-9][0-9]{3})\.([1-9][0-9]?)\.([1-9][0-9]?)(\.([1-9][0-9]{0,4}))?$'
    [[ $1 =~ $pattern ]] || return 1
    (( ${BASH_REMATCH[5]:-0} <= 65535 )) || return 1
    date -u -d "${BASH_REMATCH[1]}-${BASH_REMATCH[2]}-${BASH_REMATCH[3]}" +%F >/dev/null 2>&1
}

version() {
    local value
    value=$(<"$root/$version_file")
    valid_version "$value" || die "Invalid date version: $value"
    printf '%s\n' "$value"
}

next_version() {
    local day=$1 tags tag year month dom revision latest=-1 base
    [[ $day =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || die "Invalid date: $day"
    base=$(date -u -d "$day" '+%Y.%-m.%-d')
    tags=$(git -C "$root" tag --list)
    while IFS= read -r tag; do
        tag=${tag#v}
        valid_version "$tag" || continue
        IFS=. read -r year month dom revision <<< "$tag"
        printf -v tag '%04d-%02d-%02d' "$year" "$month" "$dom"
        [[ $tag > $day ]] && die 'A future release exists; refusing a version downgrade'
        if [[ $tag == "$day" ]] && (( ${revision:-0} > latest )); then latest=${revision:-0}; fi
    done <<< "$tags"
    if (( latest >= 0 )); then base+=.$((latest + 1)); fi
    valid_version "$base" || die "Invalid date version: $base"
    printf '%s\n' "$base"
}

verify_resources() {
    local tree=$1 rows destination style extension slug path
    local -a slugs=(clear-day clear-night mostly-clear-{day,night} partly-cloudy-{day,night}
        cloudy fog-day fog-night drizzle overcast-{day,night}-{rain,sleet,snow}
        partly-cloudy-{day,night}-{rain,snow} thunderstorms-{day,night} thunderstorms-{day,night}-hail not-available)
    rows=$(jq -r '.resources[]? as $r | $r.directories[] |
        [$r.destination, ., (if $r.name | endswith("/lottie") then "json" else "svg" end)] | @tsv' "$manifest")
    [[ -n $rows ]] || return 0
    [[ -f $tree/licenses/Meteocons-MIT.txt ]] || die 'Missing Meteocons license'
    while IFS=$'\t' read -r destination style extension; do
        for slug in "${slugs[@]}"; do
            path=$tree/$destination/$style/$slug.$extension
            [[ -f $path && -s $path ]] || die "Missing weather resource: $path"
            if [[ $extension == json ]]; then jq -se 'length == 1' "$path" >/dev/null; fi
        done
    done <<< "$rows"
}

bundle_resources() {
    local tree=$1 cache=$2 rows resource digest url target directory stage item directories
    local -a items
    rows=$(jq -c '.resources[]?' "$manifest")
    [[ -n $rows ]] || return 0
    mkdir -p -- "$cache"
    while IFS= read -r resource; do
        digest=$(jq -r .sha256 <<< "$resource")
        url=$(jq -er .url <<< "$resource")
        target=$cache/$digest.tgz
        if [[ ! -f $target || $(sha256 "$target") != "$digest" ]]; then
            curl --fail --silent --show-error --location --proto '=https,file' --proto-redir '=https' \
                --max-time 60 --user-agent Clavis-release --output "$work/download" -- "$url"
            [[ $(sha256 "$work/download") == "$digest" ]] || die "Resource checksum mismatch: $(jq -r .name <<< "$resource")"
            mv -fT -- "$work/download" "$target"
        fi
        # Check the full archive before extraction; never unpack directly into the checkout.
        tar --quoting-style=escape -tzf "$target" | awk '
            !/^package(\/|$)/ || /(^|\/)\.\.(\/|$)/ || /\\/ { bad=1 } END { exit bad }' || die 'Invalid resource archive path'
        tar -tvzf "$target" | awk '!/^[-d]/ { bad=1 } END { exit bad }' || die 'Resource links and special files are not supported'
        stage=$(mktemp -d "$work/resource.XXXXXXXX")
        tar --no-same-owner --no-same-permissions -xzf "$target" -C "$stage"
        directory=$tree/$(jq -r .destination <<< "$resource")
        mkdir -p -- "$directory"
        directories=$(jq -er '.directories[]' <<< "$resource")
        mapfile -t items <<< "$directories"
        for item in "${items[@]}" manifest.json package.json; do
            [[ -e $stage/package/$item ]] || continue
            cp -R -- "$stage/package/$item" "$directory/"
        done
        find "$directory" -type f -exec chmod 644 {} +
    done <<< "$rows"
    verify_resources "$tree"
}

source_archive() {
    local output=$1 working=$2 release commit epoch timestamp prefix tree path allowlist
    local -a roots
    release=$(version)
    commit=$(git -C "$root" rev-parse HEAD)
    epoch=$(git -C "$root" show -s --format=%ct "$commit")
    timestamp=$(date -u -d "@$epoch" +%FT%TZ)
    prefix=$name-$release
    tree=$work/$prefix
    mkdir -p -- "$tree" "$output"
    allowlist=$(jq -er '.sourceRoots[]' "$manifest") || die 'Missing or empty source allowlist'
    mapfile -t roots <<< "$allowlist"
    if [[ $working == true ]]; then
        git -C "$root" ls-files -z --cached --others --exclude-standard -- "${roots[@]}" |
            while IFS= read -r -d '' path; do
                [[ ! -L $root/$path ]] || die "Refusing source symlink: $path"
                if [[ -f $root/$path ]]; then printf '%s\0' "$path"; fi
            done | tar -C "$root" --null --no-recursion -T - -cf - | tar -C "$tree" -xf -
    else
        git -C "$root" archive --format=tar "$commit" -- "${roots[@]}" | tar -C "$tree" -xf -
    fi
    [[ -z $(find "$tree" ! -type f ! -type d -print -quit) ]] || die 'Refusing source link or special file'
    [[ $(<"$tree/$version_file") == "$release" ]] || die 'Version differs from HEAD; commit it or use --working-tree'
    bundle_resources "$tree" "$output/resource-cache"
    jq -n --arg version "$release" --arg commit "$commit" --arg buildTime "$timestamp" --argjson workingTree "$working" \
        '{$version, $commit, $buildTime, $workingTree}' > "$tree/RELEASE.json"
    tar -C "$work" --sort=name --mtime="@$epoch" --owner=0 --group=0 --numeric-owner \
        --mode='u+rw,go+r,go-w,a+X' -cf - "$prefix" | gzip -n > "$work/archive.tar.gz"
    mv -fT -- "$work/archive.tar.gz" "$output/$prefix.tar.gz"
    realpath -- "$output/$prefix.tar.gz"
}

render() {
    local output=$1 archive=$2 pkgrel=$3 prefix release digest file
    [[ $pkgrel =~ ^[1-9][0-9]*$ ]] || die 'pkgrel must be positive'
    prefix=${archive##*/}
    prefix=${prefix%.tar.gz}
    release=$(tar -xOzf "$archive" -- "$prefix/$version_file")
    valid_version "$release" || die "Invalid date version: $release"
    [[ ${archive##*/} == "$name-$release.tar.gz" ]] || die 'Archive name does not match the release version'
    digest=$(sha256 "$archive")
    mkdir -p -- "$output"
    jq -ejr --arg ver "$release" --arg rel "$pkgrel" --arg digest "$digest" \
        --rawfile template "$root/packaging/arch/PKGBUILD.in" '
        def array: "(" + (reduce .[] as $x ([]; if index($x) then . else . + [$x] end) | @sh) + ")";
        ({PKGVER:$ver, PKGREL:$rel, SHA256:$digest,
         MAKEDEPENDS:(.build | map(.package) | array), CHECKDEPENDS:(.check | map(.package) | array)}
        + (reduce (.packages | to_entries[]) as $p ({};
            ($p.key | ascii_upcase | gsub("-";"_")) as $key |
            .[$key+"_DEPENDS"] = ($p.value.runtime | map(.package) | array) |
            .[$key+"_OPTDEPENDS"] = ($p.value.optional | map(.package+": "+.purpose) | array)))) as $vars |
        $template | gsub("@(?<key>[A-Z_0-9]+)@"; $vars[.key] // error("Unknown PKGBUILD field: "+.key))
    ' "$manifest" > "$output/PKGBUILD"
    for file in "$root"/packaging/arch/*.{install,hook}; do cp -- "$file" "$output/"; done
    (cd -- "$output" && makepkg --printsrcinfo > .SRCINFO)
}

installer() {
    local output=$1 release
    release=$(version)
    # Only embed the installer's source. No interpreter runs while generating it.
    jq -ejr --arg release "v$release" --rawfile launcher "$root/scripts/install/launcher.sh.in" \
        --rawfile code "$root/scripts/install/arch.py" '
        ([.packages["clavis-shell"] | (.runtime[], .optional[]) | select(.defaultInstall) | .package] | join(" ")) as $defaults |
        (.installerRelease = $release | tojson | tojson) as $data |
        ($code | sub("(?m)^DATA = None$"; "DATA = json.loads("+$data+")")) as $program |
        $launcher | sub("@DEFAULT_PACKAGES@"; $defaults) | sub("@INSTALLER_PYTHON@"; $program)
    ' "$manifest" > "$output"
    chmod 755 "$output"
}

checksums() (
    cd -- "$1"
    shopt -s dotglob
    for file in *; do
        [[ -f $file && $file != SHA256SUMS ]] || continue
        [[ ! -L $file && $file =~ ^[A-Za-z0-9_.+-]+$ ]] || die "Invalid asset: $file"
        sha256sum -- "$file"
    done > "$work/sums"
    mv -fT -- "$work/sums" SHA256SUMS
)

verify_assets() (
    local release=${2#v} commit=$3 source file line binary arch key value bundled index=SHA256SUMS
    local pattern='^([a-f0-9]{64})  ([A-Za-z0-9_.+-]+)$'
    local -A sums=() fields=()
    local -a records binaries=() packages required=(PKGBUILD .SRCINFO)
    cd -- "$1"
    valid_version "$release" || die "Invalid date version: $release"
    source=$name-$release.tar.gz
    required+=("$source")
    if [[ $name == clavis-shell ]]; then required+=(install-arch.sh); fi
    [[ -f $index && ! -L $index ]] || die 'Missing checksums'
    mapfile -t records < "$index"
    for line in "${records[@]}"; do
        [[ $line =~ $pattern ]] || die 'Invalid release checksum entry'
        file=${BASH_REMATCH[2]}
        [[ $file != "$index" && ! -v sums[$file] && -f $file && ! -L $file ]] || die "Invalid or duplicate asset: $file"
        sums[$file]=${BASH_REMATCH[1]}
        [[ $(sha256 "$file") == "${sums[$file]}" ]] || die "Release asset checksum mismatch: $file"
        if [[ $file == *.pkg.tar.* ]]; then binaries+=("$file"); fi
    done
    for file in "${required[@]}"; do [[ -v sums[$file] ]] || die "Missing asset: $file"; done
    while read -r key _ value; do
        case $key in
            install) [[ -v sums[$value] ]] || die "Missing install script: $value" ;;
            pkgver|pkgrel|pkgbase|sha256sums) fields[$key]=${fields[$key]:-$value} ;;
        esac
    done < .SRCINFO
    [[ ${fields[pkgver]} == "$release" && ${fields[pkgbase]} == "$name" ]] || die 'Release tag and metadata disagree'
    [[ ${fields[sha256sums]} == "${sums[$source]}" ]] || die 'Source checksum does not match .SRCINFO'
    if [[ $name == clavis-shell ]]; then
        arch=$(jq -er .arch "$manifest")
        mapfile -t packages < <(jq -r '.packages | keys[]' "$manifest")
        [[ ${#packages[@]} -gt 0 && ${#binaries[@]} -eq ${#packages[@]} ]] || die 'Wrong binary package count'
        for package in "${packages[@]}"; do
            binary=$package-$release-${fields[pkgrel]}-$arch.pkg.tar.zst
            [[ -v sums[$binary] ]] || die "Missing binary package: $binary"
        done
    fi
    tar -xOzf "$source" -- "$name-$release/RELEASE.json" |
        jq -se --arg version "$release" --arg commit "$commit" \
            'length == 1 and (.[0] | .version == $version and .commit == $commit and .workingTree == false)' >/dev/null ||
        die 'Release archive does not match the tested tag commit'
    bundled=$(tar -xOzf "$source" -- "$name-$release/$version_file")
    [[ $bundled == "$release" ]] || die 'Release source version mismatch'
    printf 'Release assets match their checksums, date tag and source commit\n'
)

command=${1:?Missing release command}
shift
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
working=false ci=false directory=$root pkgrel=1
day='' output='' archive='' cache='' tag='' commit=''
args=()
while (( $# )); do
    case $command:$1 in
        source:--working-tree) working=true ;;
        dependencies:--ci) ci=true ;;
        next-version:--date) day=${2:?}; shift ;;
        source:--output|installer:--output|render:--output) output=${2:?}; shift ;;
        render:--archive) archive=${2:?}; shift ;;
        render:--pkgrel) pkgrel=${2:?}; shift ;;
        bundle-resources:--directory) directory=${2:?}; shift ;;
        bundle-resources:--cache) cache=${2:?}; shift ;;
        verify-assets:--tag) tag=${2:?}; shift ;;
        verify-assets:--commit) commit=${2:?}; shift ;;
        *:--*) die "Unknown option: $1" ;;
        *) args+=("$1") ;;
    esac
    shift
done
case $command in
    stamp|checksums|verify-assets) (( ${#args[@]} == 1 )) || die 'Expected one positional argument' ;;
    *) (( ${#args[@]} == 0 )) || die 'Unexpected argument' ;;
esac
case $command in
    version) version ;;
    next-version) next_version "${day:-$(TZ=Asia/Shanghai date +%F)}" ;;
    stamp)
        valid_version "${args[0]}" || die "Invalid date version: ${args[0]}"
        printf '%s\n' "${args[0]}" > "$root/$version_file" ;;
    source) source_archive "${output:?}" "$working" ;;
    render) render "${output:?}" "${archive:?}" "$pkgrel" ;;
    bundle-resources) bundle_resources "$directory" "${cache:?}" ;;
    verify-resources) verify_resources "$root" ;;
    installer) installer "${output:?}" ;;
    checksums) checksums "${args[0]}" ;;
    verify-assets) verify_assets "${args[0]}" "${tag:?}" "${commit:?}" ;;
    dependencies)
        jq -r --argjson ci "$ci" '
            .build + .check + (if $ci then .ci else [] end) | INDEX(.package)[] | [.aur // "-", .package] | @tsv
        ' "$manifest" ;;
    *) die "Unknown release command: $command" ;;
esac
