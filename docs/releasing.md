# GitHub releases

Use **Actions → Check** to [validate without publishing](development-checks.md). Use
**Actions → Release → Run workflow** only for an authorized release. Select the source
commit, branch or tag with `ref`. Publishing is separate from merging a pull request.

## Trust and versioning

- Checks and builds have read-only repository access. Only the publishing job needs
  `contents: write` and the protections of the `release` environment. No AUR publishing
  credentials are required. Third-party build dependencies may still require AUR access.
- Releases are serialized. Versions use the Asia/Shanghai date in `YYYY.M.D` form, with
  `.1`, `.2` and so on for subsequent releases that day. Invalid or regressing dates are rejected.
  The release tag identifies a tested release commit; version bumps do not go to the default branch.
- The package and all first-party components share a release. A machine protocol's
  `schemaVersion` is independent of the release date.

## Release assets

Publish the tested `clavis-shell-<version>-<pkgrel>-x86_64.pkg.tar.zst`, complete source archive,
`PKGBUILD`, `.SRCINFO`, `clavis-shell.install`, installer and `SHA256SUMS`. GitHub exposes
`.SRCINFO` as `default.SRCINFO`; verification uses the original name. Do not commit generated
packaging files into the source being hashed.

The source archive includes allowlisted tracked files, the pinned weather resources and their
licenses. It excludes local profiles, caches and uncommitted changes. `RELEASE.json` identifies
the release commit. Its `buildTime` is the commit timestamp, not the time compilation finished.
GitHub's automatic tag archive is not a substitute. The authoritative inputs are the
[manifest](../packaging/dependencies.json) and [Arch template](../packaging/arch/PKGBUILD.in).

The build must validate the checkout and separately build and test the packaged source in an
isolated Arch environment. Verify the binary package's name, version, dependencies, installed
modules and tools, and inactive device policy. The publisher verifies the transferred commit and
assets before pushing the tag. Publish only after the complete draft has been uploaded.
The source-based [installer](installation.md) and precompiled package are distinct delivery paths.

## Failure and recovery

Inspect existing tags, drafts and public assets after a failed publication. A new run recalculates the
version from existing tags; it does not resume an old draft. Do not overwrite published assets. Even a
packaging-only correction needs a new validated release. Check artifacts are for verification,
not publication. Successful CI does not prove graphical-session behavior or hardware support.
