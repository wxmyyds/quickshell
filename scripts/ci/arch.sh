#!/usr/bin/env bash
# Runs only inside an ephemeral Arch CI container, never on the developer host.
set -euo pipefail
[[ ${CLAVIS_CI_CONTAINER:-} == 1 && -f /.dockerenv && $(id -u) == 0 ]] || {
    printf 'arch.sh requires the disposable Arch CI container.\n' >&2
    exit 1
}
root=$(git rev-parse --show-toplevel)
cd "$root"
export QT_QPA_PLATFORM=offscreen QT_QPA_PLATFORMTHEME=
export XDG_RUNTIME_DIR=/tmp/clavis-ci-runtime
packages_dir=$root/.packaging/packages

prepare() {
    if ! id builder >/dev/null 2>&1; then useradd --create-home builder; fi
    printf 'builder ALL=(root) NOPASSWD: /usr/bin/pacman\n' > /etc/sudoers.d/clavis-builder
    chmod 440 /etc/sudoers.d/clavis-builder
    chown -R builder:builder "$root"

    dependency_text=$(scripts/ci/release.sh dependencies --ci)
    mapfile -t dependency_rows <<< "$dependency_text"
    official=() aur=()
    for row in "${dependency_rows[@]}"; do
        IFS=$'\t' read -r source package <<< "$row"
        if [[ $source == - ]]; then official+=("${package%%[<>=]*}"); else aur+=("$source"); fi
    done
    pacman -Syu --needed --noconfirm "${official[@]}"
    mkdir -p .packaging/ci-deps
    chown builder:builder .packaging .packaging/ci-deps
    for base in "${aur[@]}"; do
        [[ ! -d .packaging/ci-deps/$base ]] || continue
        runuser -u builder -- git clone --depth 1 -- "https://aur.archlinux.org/$base.git" ".packaging/ci-deps/$base"
        (
            cd ".packaging/ci-deps/$base"
            # makepkg --install handles optional debug archives that --packagelist
            # predicts even when the package contains no debug symbols.
            runuser -u builder -- makepkg --syncdeps --install --needed --noconfirm
        )
    done
    install -d -m 700 -o builder -g builder "$XDG_RUNTIME_DIR"
    runuser -u builder -- scripts/ci/release.sh bundle-resources --cache .packaging/release/resource-cache
}

check() {
    actionlint
    # check.sh compares the work tree to HEAD. On a clean runner also check the
    # committed diff, without imposing a format migration on untouched legacy QML.
    if [[ -n ${CLAVIS_DIFF_BASE:-} && ! $CLAVIS_DIFF_BASE =~ ^0+$ ]]; then
        git diff --check "$CLAVIS_DIFF_BASE" HEAD --
        git diff --name-only --diff-filter=ACMRT -z "$CLAVIS_DIFF_BASE" HEAD -- '*.qml' |
            while IFS= read -r -d '' file; do
                case $file in
                    build/*|generated/*|third-party/*|vendor/*) continue ;;
                esac
                runuser -u builder -- /usr/lib/qt6/bin/qmlformat "./$file" </dev/null | diff -u -- "$file" -
            done
    fi
    runuser -u builder -- scripts/dev/check.sh --full
}

package() {
    local name archive
    name=$(jq -er '.name' packaging/dependencies.json)
    # This archive is built and tested independently of the checkout and sibling repos.
    runuser -u builder -- scripts/ci/release.sh source --output .packaging/release
    archive="$root/.packaging/release/$name-$(scripts/ci/release.sh version).tar.gz"
    runuser -u builder -- scripts/ci/release.sh render --archive "$archive" --output .packaging/release
    runuser -u builder -- mkdir "$packages_dir"
    (
        cd .packaging/release
        runuser -u builder -- env PKGDEST="$packages_dir" PKGEXT=.pkg.tar.zst \
            makepkg --cleanbuild --force --noconfirm
    )
}

verify() {
    local version
    version=$(scripts/ci/release.sh version)
    shopt -s nullglob
    runuser -u builder -- env CLAVIS_CI_CONTAINER=1 scripts/ci/check-package.sh "$packages_dir"/*.pkg.tar.zst
    runuser -u builder -- scripts/ci/release.sh installer --output .packaging/release/install-arch.sh
    find "$packages_dir" -maxdepth 1 -name '*.pkg.tar.zst' ! -name '*-debug-*.pkg.tar.zst' \
        -exec cp -t .packaging/release -- {} +
    runuser -u builder -- scripts/ci/release.sh checksums .packaging/release
    scripts/ci/release.sh verify-assets .packaging/release --tag "v$version" --commit "$(git rev-parse HEAD)"
}

case ${1:-} in
    prepare|check|package|verify) "$1" ;;
    *) printf 'Usage: arch.sh prepare|check|package|verify\n' >&2; exit 2 ;;
esac
