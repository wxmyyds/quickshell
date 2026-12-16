# Date releases on GitHub

Each repository builds and tests independently. Release tooling reads `packaging/dependencies.json`,
the version file named there, and `packaging/arch/PKGBUILD.in`. Generated `PKGBUILD` and `.SRCINFO`
are release artifacts suitable for manual Arch packaging; they are not committed back into the source being hashed.
GitHub exposes the hidden `.SRCINFO` asset as `default.SRCINFO`; `SHA256SUMS` retains the
original `.SRCINFO` name and the installer maps the download back to that name.
Check and Release use `scripts/ci/release.sh` for versions, pinned resources, reproducible sources,
Arch metadata, installer assembly and checksums. `scripts/ci/check-package.sh` inspects pacman archives.
These Bash tools use jq, Git, GNU tar, gzip, curl, bsdtar and makepkg. The build still uses Python
for search catalog generation and contract tests. The generated installer embeds its Python payload
without executing it during assembly. Native packaging uses CMake/Ninja and DESTDIR staging.

## GitHub configuration

The publishing job uses the automatic `GITHUB_TOKEN` with `contents: write`. No AUR account,
SSH key, AUR secrets or AUR variables are required. Existing AUR settings are unused.
The `release` environment can retain normal GitHub reviewer/branch protections if configured.
PR and build jobs keep read-only repository access and receive no publishing credentials.

The workflows publish GitHub Releases and Arch packaging files. They do not upload packages
to AUR or require this project's packages to be registered there. The single `clavis-shell` package base also produces
`clavis-keyboard-access` and `clavis-cpu-power-access`.
Clavis's build still downloads external AUR build dependencies such as `libcava`
anonymously, so availability of those sources can still affect its build. M3Shapes
is a fixed source snapshot included in Clavis's source archive and needs no external package.

All first-party backends and policies use the same release. Machine `schemaVersion` is unrelated to the date version.

## Normal release

Open Actions → Release → Run workflow on the branch containing the updated workflow.
Select the source commit/branch/tag in `ref`. The workflow:

1. Allocates the next version using the Asia/Shanghai date: `2026.9.12`, then `.1`, `.2`, etc.
   Invalid dates and versions older than existing date tags are rejected. Releases are serialized.
2. Updates the one version file in a temporary release commit and creates a local date tag.
   It does not commit version bumps to the default branch.
3. Runs repository checks and builds the actual source archive with makepkg in a disposable
   Arch container, without another checkout.
4. Verifies the assets against their checksums, version and source commit in the build job.
   Transfers the tested commit as a Git bundle to the publishing job, which verifies the
   downloaded assets again before pushing the tag.
5. Creates a draft and uploads all assets, then publishes the GitHub release and marks it
   latest. AUR registration and package availability do not gate this publishing step.

Source archives use a whitelist of tracked roots, normalized ownership/modes and commit timestamps.
They exclude local profiles, caches and uncommitted files. `RELEASE.json` records the exact release
commit and build timestamp. Clavis's complete source asset also includes checksum-pinned weather
resources and their license; GitHub's automatic tag archive is not a substitute for that asset.
Clavis release assets include the tested precompiled
`clavis-shell-<version>-<pkgrel>-x86_64.pkg.tar.zst`, source archive, package metadata,
checksums, installer, both separate access packages and the CPU policy hook and removal script. Debug packages remain CI diagnostics. The binary is covered by
`SHA256SUMS`; publishing rejects a missing or incorrectly versioned binary filename.
`arch-cloud-pkgs` consumes this precompiled package from the latest formal release
instead of rebuilding Clavis. The one-command installer continues to build from the
verified release sources; publishing a binary does not change that installer path.

Builds/test logs are attached to Actions. QML advisory warning counts and retained logs remain
visible; advisory output is not described as zero warnings. Hardware and graphical-session
acceptance requires a separate Arch/Niri test session, without using the maintainer's live desktop.
Validate weather animation/fallback, symbol fonts, map rendering, system metrics, keyboard state,
recording, clipboard and opt-in service activation before announcing the first release.

## Failed publishing and package-only changes

Inspect a failed publishing job before retrying: a pushed tag or partially uploaded draft may
already exist. The workflow does not overwrite public assets. Starting a new release allocates
the next date version; it does not resume an older draft. The old AUR-only `retry_tag` input has
been removed.

If an earlier workflow already published a complete GitHub release and then failed at AUR
synchronization, verify its assets against its tag before marking that existing release latest
in GitHub. No AUR synchronization is needed. If no release was published, dispatch the updated
workflow normally.

For a packaging-only fix, validate the change through Check and dispatch a new date release.
Do not replace published assets.

The Clavis one-command installer resolves first-party packages from GitHub Releases, including
both optional permission packages, pinned to the installer's release. Missing assets or failed checksum/version
checks stop installation; first-party resolution does not fall back to AUR. Third-party AUR
dependencies remain unchanged. Source development entry points remain available in each repository.

## Validation without deployment

Use Actions → Check → Run workflow on the branch to validate. This fork runs builds,
automated tests, packaging and releases only in Actions. The development host is limited
to diff, syntax, formatting and data parsing checks. Do not use `scripts/ci/arch.sh` as a
host setup script: it installs build dependencies inside a disposable Arch container.

For pull requests and pushes with a baseline, Check compares whitespace and changed QML
formatting against the event's base commit. It also runs the full repository checks, builds
the source archive with makepkg, and checks the resulting packages in a dedicated output
directory. This includes the installed version, dependencies, native QML modules and
all native commands and the separation of optional authorization policies. The `arch-package` artifact contains only the base package. `arch-optional-access` contains the two opt-in policies.

Both workflows call `.github/workflows/arch.yml`. Pushes to `main` and `ci/**`, PRs and
manual Check runs validate the release layout without publishing. Only a manual Release run
exports the tested tag bundle for the separate write-enabled publish job. The `arch-check` and `release-logs` artifacts retain available check logs and
CTest logs for both the checkout and the package build.
