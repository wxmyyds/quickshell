# M3Shapes

This directory contains the M3Shapes source snapshot used by Clavis.

- Upstream: <https://github.com/soramanew/m3shapes>
- Snapshot: `8a6fe8961749887d677700b6508e0c9249968b7e` (2026-09-18)
- License: Apache License 2.0, see `LICENSE`.
- Scope: upstream `include/` and `src/` are copied unchanged, including the
  smooth-shape shaders. The surrounding CMake file is Clavis's integration
  recipe and builds the source as the shared QML module with URI `Clavis.M3Shapes`.

Clavis installs the generated module under its normal Qt QML import root. The
module is therefore available to both the build-tree shell and installed shell
without `qt6-m3shapes-git` or another external M3Shapes package. Its private URI
and install directory avoid file conflicts with the system `M3Shapes` module.

To update the snapshot, clone the upstream repository at a fixed commit and
replace `include/`, `src/`, and `LICENSE`. Review the source file list in this
CMake file and update the license/provenance documentation together with the
snapshot.
