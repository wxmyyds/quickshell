#!/usr/bin/env bash
# Inspect pacman metadata and the actual installed tree, not the PKGBUILD source.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)
manifest=$root/packaging/dependencies.json
version_file=$(jq -er .versionFile "$manifest")
version=$(<"$root/$version_file")
prefix=etc/xdg/quickshell/clavis/

die() { printf 'check-package: %s\n' "$*" >&2; exit 1; }

check_files() {
    local archive=$1 listing file module directory style installed
    local expressive=false icons=false
    local -a required=(
        "${prefix}shell.qml" "${prefix}AppShell.qml" "${prefix}Common/generated/SearchCatalog.js"
        "${prefix}licenses/Meteocons-MIT.txt" "${prefix}licenses/M3Shapes-Apache-2.0.txt"
        "${prefix}licenses/MaterialColorUtilities-Apache-2.0.txt" "${prefix}licenses/Cavacore-MIT.txt"
        "${prefix}assets/icons/weather/meteocons/lottie/fill/not-available.json"
        usr/bin/clavis-mcu usr/bin/clavis-niri-config usr/lib/systemd/user/clavis-shell.service
        .INSTALL usr/share/clavis/71-clavis-keyboard-leds.rules usr/bin/clavis-access
        usr/bin/key usr/bin/clavis-ctl usr/bin/clavis-recording usr/bin/clavis-clipboard usr/bin/clavis-keyboard
        usr/bin/clavis-sysmon usr/lib/clavis/clavis-cpu-power usr/lib/systemd/user/clavis-clipboard.service
    )
    installed=$(bsdtar -xOf "$archive" "${prefix}VERSION")
    [[ $installed == "$version" ]] || die 'Wrong installed Clavis version'
    for module in Weather WeatherMap Cava Lyrics Runtime I18n Keyboard Niri Gamma Media DesktopCards M3Shapes Files WindowPreview; do
        directory=usr/lib/qt6/qml/Clavis/$module
        required+=("$directory/qmldir" "$directory/libClavis$module.so"
                   "$directory/libClavis${module}plugin.so" "$directory/Clavis$module.qmltypes")
    done
    for style in fill flat line monochrome; do
        required+=("${prefix}assets/icons/weather/meteocons/svg/$style/not-available.svg")
    done
    listing=$(bsdtar -tf "$archive")
    while IFS= read -r file; do
        case $file in
            home/*|usr/local/*|usr/etc/*|/*|../*|*/../*) die "Outside distribution layout: $file" ;;
            usr/bin/cava|*/libcava.so*|*/libcavacore.so*|*/libcavacore.a)
                die "Standalone CAVA component in shell package: $file" ;;
            "${prefix}assets/icons/rclone/"*|"${prefix}Modules/Keystone/CloudUploadContent/"*|\
            "${prefix}Services/RcloneService.qml"|"${prefix}Services/CloudUploadService.qml")
                die "Retired cloud storage component in installed shell: $file" ;;
            "${prefix}scripts/"*.py) die "Python helper in installed shell: $file" ;;
            "${prefix}scripts/system/overview.sh"|"${prefix}scripts/capture/screenshot_to_clipboard.sh")
                die "Obsolete wallpaper or screenshot helper in installed shell: $file" ;;
            etc/udev/*|etc/clavis-cpu-power.enabled|usr/lib/udev/rules.d/*|usr/share/libalpm/hooks/*|usr/lib/clavis/cpu-power-access)
                die "Unexpected authorization policy in base package: $file" ;;
            "${prefix}scripts/dev/"*|"${prefix}scripts/ci/"*|"${prefix}scripts/install/"*)
                die "Development tool in installed shell: $file" ;;
            "${prefix}assets/fonts/google-sans-flex/"*.ttf) expressive=true ;;
            "${prefix}assets/fonts/simple-icons/"*.ttf) icons=true ;;
        esac
    done <<< "$listing"
    # Resolve the installed dispatcher and its private Qt library from the extracted archive.
    if [[ ${CLAVIS_CI_CONTAINER:-} == 1 ]]; then
        (
            local stage dynamic
            stage=$(mktemp -d)
            trap 'rm -rf -- "$stage"' EXIT
            bsdtar -xf "$archive" -C "$stage" usr/bin usr/lib/qt6/qml/Clavis/{Files,Cava}
            dynamic=$(LC_ALL=C readelf -dW "$stage/usr/lib/qt6/qml/Clavis/Cava/libClavisCava.so")
            [[ $dynamic != *'[libcava.so'* && $dynamic != *'[libcavacore.so'* ]] ||
                die 'Spectrum plugin requires an external CAVA library'
            [[ $dynamic == *'[libfftw3.so'* ]] || die 'Spectrum plugin does not link system FFTW'
            [[ $(readlink "$stage/usr/bin/key") == clavis-ctl ]] || die 'Wrong compatibility link'
            "$stage/usr/bin/key" version --json |
                jq -e --arg version "$version" '.ok and .version == $version and .schemaVersion == 1' >/dev/null
        )
    fi
    $expressive || die 'Missing bundled expressive font'
    $icons || die 'Missing bundled brand icon font'
    listing=$'\n'$listing$'\n'
    for file in "${required[@]}"; do
        [[ $listing == *$'\n'"$file"$'\n'* ]] || die "Missing package resource: $file"
    done
}

seen=false
for archive in "$@"; do
    metadata=$(bsdtar -xOf "$archive" .PKGINFO | jq -Rn '
        reduce (inputs | select(contains(" = ")) | split(" = ")) as $row ({};
            .[$row[0]] += [($row[1:] | join(" = "))])')
    name=$(jq -er '.pkgname | select(length == 1) | first' <<< "$metadata")
    [[ $name != *-debug ]] || continue
    [[ $name == clavis-shell ]] || die "Unexpected package: $name"
    if $seen; then die "Duplicate package output: $name"; fi
    seen=true
    jq -en --argjson info "$metadata" --arg version "$version" --slurpfile manifest "$manifest" '
        $manifest[0] as $m | $m.packages[$info.pkgname[0]] as $p |
        if $p == null then error("Unexpected package")
        elif $info.arch != [$m.arch] then error("Wrong package architecture")
        elif ($info.pkgver | length) != 1 or ($info.pkgver[0] | sub("-[^-]+$"; "")) != $version
          then error("Wrong package version")
        elif (($info.depend // []) | unique) != ($p.runtime | map(.package) | unique)
          then error("Wrong runtime dependencies: \($info.depend)")
        elif (($info.optdepend // []) | unique) != ($p.optional | map(.package+": "+.purpose) | unique)
          then error("Wrong optional dependencies: \($info.optdepend)")
        else true end' >/dev/null
    check_files "$archive"
    printf 'Package verified: %s %s\n' "$name" "$version"
done
$seen || die 'Missing clavis-shell package'
