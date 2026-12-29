# Dependencies

[packaging/dependencies.json](../packaging/dependencies.json) is the authoritative package list.
It supplies the Arch package metadata and installer profile. Change requirements there, not in
generated `PKGBUILD` or `.SRCINFO` files.

| Manifest section | Purpose |
| --- | --- |
| `build` and `check` | Build and test dependencies for the source package |
| `ci` | Additional tools for repository checks, not installer requests |
| `packages["clavis-shell"].runtime` | Required by the installed package |
| `packages["clavis-shell"].optional` | Feature-specific packages; the full installer selects only entries with `defaultInstall: true` |
| `resources` | External assets pinned by URL and checksum for the release source |

To see the exact runtime and optional lists for this checkout:

```bash
jq -r '.packages["clavis-shell"] | to_entries[] | .key as $kind |
  .value[] | [$kind, .package, .purpose] | @tsv' packaging/dependencies.json
```

The [installer dry run](installation.md#one-command) shows what the selected release requests.
All declared third-party packages are available from the official Arch repositories.
The installer respects supported providers already present; installing the package alone does
not pull in optional dependencies.

## Runtime capabilities

Clavis needs Niri and Quickshell with networking, Bluetooth, PAM, PipeWire and UPower support.
The presence of a package does not guarantee a running service, suitable hardware or access rights.

- **Battery and media:** `upower` supplies battery data. `brightnessctl` controls the backlight and
  `playerctl` handles media shortcuts. All three are required. External display control via `ddcutil`
  is optional and requires DDC access. Power mode switching via `power-profiles-daemon` is optional
  and not selected by default, so existing power management is not replaced.
- **Connectivity and sound:** NetworkManager, BlueZ and PipeWire provide their respective features.
  The audio spectrum uses the bundled CAVA core and system FFTW, not a separate CAVA package.
  The installer does not switch audio servers, replace GPU drivers or start system daemons.
- **Color picker:** Niri provides screen color selection. Clavis copies the selected color as
  `#RRGGBB` with `wl-copy`. Cancellation leaves the clipboard unchanged. No history watcher is needed.
- **Screenshots and recording:** Niri provides screenshot actions. Clavis has its own recording
  region selector. The recording CLI uses `slurp` only when a region needs to be selected
  interactively. Recording and audio processing require separate optional tools.
- **Cloud storage:** `rclone` manages cloud connections, queries storage usage and backs up folders.
  Credentials for cloud storage and map providers belong to the user. Installation does not
  configure a credential store.
- **Device access:** Keyboard and protected CPU power access require separate, explicit
  [authorization](installation.md#explicit-choices). Missing access must not disable unrelated metrics.

## Bundled resources

Clavis ships its own `Clavis.M3Shapes` module, Material Color Utilities, Google Sans Flex and the
Simple Icons font. Clavis requires the system package `ttf-material-symbols-variable` for
Material Symbols Rounded and Outlined. Release sources include the verified Meteocons assets;
a Git checkout needs [separate resource preparation](development.md).
See [third-party notices](../licenses/README.md) for provenance and licensing.

## Weather place names

Saved coordinates remain authoritative. Reverse geocoding supplies only a display name and must
not change the location, forecast or map position. Clavis follows the public
[Nominatim usage policy](https://operations.osmfoundation.org/policies/nominatim/): requests are
identified, rate-limited and cached, with OpenStreetMap attribution. Dragging the map does not
send geocoding requests. Set `CLAVIS_GEOCODING_URL` before launch to use a compatible endpoint;
changing the endpoint invalidates its cache. Automatic location is a separate service.
