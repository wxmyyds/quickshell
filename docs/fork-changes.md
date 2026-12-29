# Fork integration boundaries

Clavis forked from [StatIndet/quickshell at `fc1d5fa`](https://github.com/StatIndet/quickshell/commit/fc1d5fa).
Use this guide to review upstream changes. Git history records individual fixes; this page identifies
behavior that must survive a sync. Compare the affected code and contracts on both sides before merging.

## Player data and desktop services

- [Lyrics](architecture/runtime-compatibility.md) come only from the active player. Preserve Cirrus
  socket authentication, synchronization and the display-only lyric surface. Do not restore local
  lyric discovery, network lookup, persistent caching or an alternative provider.
- Keep backlight controls usable without an external display controller. Preserve wheel control for
  brightness, volume and microphone gain. Idle actions must respect the loaded policy and changes
  to timeouts and inhibitors without requiring a session restart.
- Keep [Niri configuration](architecture/config-isolation.md) under user control. Preserve existing
  bindings, external edits, explicit setup and reversible display previews. Do not embed checkout paths.

## Presentation

- Clavis owns both [wallpaper surfaces](wallpaper-backends.md). Do not add a parallel desktop renderer.
  Closed sidebars must leave no blur or input region behind. While open, blur follows the visible shape.
- Preserve the [shared design system](md3e-guidelines.md), including grouped settings, consistent
  Keystone surfaces, legible fractional scaling and shared icon and color roles. Keep quick controls
  stable while opening and preserve access to Bluetooth device details and errors.
- Settings navigation, shortcut configuration and [Spotlight](architecture/spotlight-search.md) must
  agree on available actions. Do not restore obsolete window controls or duplicate catalog entries.

## Distribution

- Keep the checkout self-contained. Build the bundled shape and color libraries with Clavis;
  retain source attribution and [licenses](../licenses/README.md).
- Preserve this fork's [release and verification boundaries](releasing.md), including the single
  `clavis-shell` package, verified source and binary assets, and opt-in device access. Upstream
  packaging changes must not redirect downloads or publishing to another repository.
