# Fork differences from upstream

This fork of [StatIndet/quickshell](https://github.com/StatIndet/quickshell) is
based on upstream commit `fc1d5fa` (2026-11-12). This file records only the
differences from that upstream base; it does not describe features shared with
upstream.

## Lyrics: Cirrus observation sockets

Upstream reads lyrics from local files and its own lyric provider. This fork
removes that path and consumes only player-provided lyrics.

- Native `Clavis.Lyrics` (`core/plugin/lyrics/src/lyrics.{h,cpp}`) is rewritten to
  select the current MPRIS player and, for Cirrus, subscribe to the upstream
  Cirrus observation v1 Unix socket.
- New `core/plugin/lyrics/src/observationprotocol.{h,cpp}` implements endpoint
  discovery, ownership/permission checks, `SO_PEERCRED` validation against the
  MPRIS unique owner, snapshot/lyrics/cursor paging, and the send token bucket.
  `core/plugin/lyrics/CMakeLists.txt` adds these sources and links `Qt6::DBus`.
- Discovery reads only
  `$XDG_RUNTIME_DIR/com.guang233.Cirrus/i-*/observation-v1.json`; lyric content
  arrives over the socket. No lyric files, persistent cache, online search, Python
  relay, or the old `org.cirrus.Lyrics1` interface are used.
- Other MPRIS players expose only `xesam:asText`.
- `Services/LyricsTrackService.qml` drops title/artist/album/identity plumbing and
  instead forwards the player's D-Bus name, metadata, and unique id to the native
  consumer; it re-syncs on metadata/dbusName/uniqueId changes.
- `Modules/Keystone/LyricsContent/LyricsContent.qml` now reads `Lyrics.currentLine`
  and `Lyrics.currentText` from the native timeline instead of computing the index
  from playback position. `VerticalLyricsLayout.qml` keeps the lead-in blank
  (never substitutes the first line) and both layouts render lyric text as
  `Text.PlainText`.
- The lyric area is display-only: no scroll, drag, wheel, click, or seek.
- `core/tests/lyrics_test.cpp` is rewritten for the new protocol;
  `core/tests/CMakeLists.txt` requires `Qt6::DBus`.
- `docs/architecture/runtime-compatibility.md` documents the Cirrus socket
  contract, paging, token bucket, track selection, and timeline rules.

## Bar: wheel handling on brightness/microphone/volume

`Modules/Bar/QuickSettings/{Brightness,Microphone,Volume}.qml` replace
`WheelHandler` with a `MouseArea` (`acceptedButtons: Qt.NoButton`), because
`RippleButton`'s `MouseArea` consumes wheel events before `WheelHandler` sees them
on Qt 6.12. `Volume.qml` also sets `wheel.accepted = true`.

## Brightness: DDC initialization fallback

`Services/Brightness.qml` adds a one-shot 1200 ms `initFallbackTimer`. When
`ddcutil` is missing the DDC probe never exits, so `onExited` never runs and
`monitor.ready` stays false; the timer initializes monitor 0 directly in that
case.

## Idle: policy gate and monitor recycle

`Services/IdleService.qml` adds a one-shot `policyLoaded` flag so idle monitors
are not created with default values before the asynchronous policy loads, and a
`scheduleRecycle()` path that toggles each stage's `IdleMonitor.enabled` to force
a clean recreation when timeout/respect-inhibitors change. This works around
upstream quickshell bug #938 (monitor losing its `isIdle` subscription when the
notification is recreated at the same address).

## Sidebars: unmap host surface when closed

`Modules/Sidebars/SidebarHostWindow.qml` keeps the full-screen host surface mapped
for the whole open/closing animation and unmaps it once both sidebars report
`panelPresented = false` (`hostPresented` bound to `visible`). This avoids a Niri
26.04 behavior where the last background-effect blur region stays stuck after a
sidebar closes. This is a workaround to remove once Niri clears the last blur
region correctly. Documented in `README.md` under "Local patches".

## Sidebars: inward rounded corners and blur region shape

`Widgets/common/EdgeRevealSurface.qml` drops the upstream 24 px inward gradient
"seam shadow" and instead rounds only the inward edge of the sidebar (the surface
spans the screen edge, so the inward top/bottom corners are the free ones). The
radius is a single `cornerRadius` property (24 px) used by both the visible
background `Rectangle` and the shape metadata exposed on `revealViewport`.
`Widgets/common/CompositorBlurRegion.qml` now forwards `topLeftRadius`,
`topRightRadius`, `bottomLeftRadius`, and `bottomRightRadius` from the source item
to its `Region` (falling back to the previous single `radius`), so the compositor
blur follows the rounded corners instead of covering the corner notches. Left and
right sidebars mirror the same geometry via `onLeft`.

## Quick Settings: toggle grid sized from sidebar width

`Modules/QuickSettings/QuickSettingsSurface.qml` derives `contentWidth` and
`baseCellWidth` from an explicit `panelWidth` property instead of its own `width`.
The surface is anchored inside a Loader, so `width` is 0 on the first binding
evaluation; that collapsed size-2 toggles to one cell and let `QuickToggleButton`'s
500 ms `baseWidth` Behavior animate them wide (short-then-wide flash). `panelWidth`
is threaded from `QuickSettingsSidebar.sidebarWidth` through `QuickSettings.qml`
and `SettingsContent.qml`.

The grid uses a fixed `toggleColumns: 7`, `toggleSpacing: 4`, and a uniform
`toggleUnitWidth` that divides `contentWidth` evenly
(`floor((contentWidth - toggleSpacing * (toggleColumns - 1)) / toggleColumns)`;
500 px / 7 columns yields 68 px units). `QuickToggleButton`'s `baseCellWidth` and
`baseCellHeight` both use that unit, so single-cell toggles are 1:1 and size-2
toggles are roughly 2:1 (`2 * unit + spacing`). Integer unit widths keep the row
edges on whole device pixels. The toggle area is otherwise a transparent `Item`
(no surrounding card), and its inner `Column` is pinned to `left/right/top/bottom`
with `togglePadding` so the row widths equal `contentWidth` exactly.

The toggle panel's `Behavior on Layout.preferredHeight` is gated by a
`heightSettled` flag with a 48 ms debounce. `toggleContent.implicitHeight` grows
`0 -> final` across several frames as the `Repeater` instantiates rows; animating
that build-up made the panel look like it fills in from the top during the reveal.
The height animation stays off until the content height stops changing, then turns
on so later user-driven size changes remain smooth.

## Quick Settings sidebar: section cards with external titles

Upstream wraps every right-sidebar group in `SettingsSection`, which draws the
title inside the card next to an icon badge. The Network, Bluetooth, Audio and
Microphone pages now use a new `Widgets/common/SidebarSection.qml` instead:

- The section title and optional supporting text sit **above** the card; the
  card only holds the content. Section titles drop their `iconName` (no icon
  before the label) and no longer take `pullExpansion`.
- `SidebarSection` is a `ColumnLayout` exposing `title`, `supportingText`,
  `contentSpacing`, `headerTrailing`, and a default `content` alias writing into
  the inner `cardBody`; the card is a `colLayer1` `Rectangle` with
  `Metrics.cornerL` radius and `Metrics.cardPadding` inner margins.
- `Widgets/common/SidebarSection.qml` is a separate component rather than
  `SettingsSection`'s `flat` mode so "outside title + content card" stays an
  explicit semantic.
- `NetworkContent.qml` additionally turns the connection summary into its own
  card (the captive-portal button stays inside it) and moves the wired/
  connection-detail/saved/available groups to `SidebarSection`.

`IdleContent.qml` intentionally still uses `SettingsSection`.

## Quick Settings: Bluetooth device detail page

`Modules/Sidebars/QuickSettings/BluetoothContent.qml` adds an in-panel third
level for a single device instead of a `more_vert` menu:

- Root state `detailAddress` / `detailAdapterId` drive `detailOpen` and
  `resolveDetailDevice()`; `openDevice()` / `closeDetail()` set them, the detail
  closes if the device disappears (`onDetailDeviceChanged`) or after a
  successful `forget` (`BluetoothService.operationSucceeded`).
- The panel `title` shows the device name while open; `backAction` closes the
  detail before returning to `settings`, and `headerTools` hide in the detail.
- List and detail are two `ColumnLayout`s switched by `visible`. The detail
  holds an error banner, a device status row with Connect/Disconnect, the
  Trust/Wake switches (paired/bonded/trusted only), and a Forget row (not for
  blocked devices).
- Device rows are now `interactive` and open the detail; the trailing control is
  a `chevron_right` `IconButton` for non-`available` categories. The per-row
  trust/wake switches and the `more_vert` menu are removed.

## Keystone: uniform 24 px expanded corner radius

`Modules/Keystone/Styles/Shared/KeystoneSurface.qml` uses 24 px for the expanded
island instead of the upstream media-specific 44 px: `targetR`'s `isMediaMode`
branch is 24, and `FullIslandFrame.expandedRadius` is a flat 24. Every expanded
content (media, lyrics, hub, tools, notifications, volume) is a backgroundless
`Item`, so its corners come from the island surface's `root.radius`; this makes
all of them share the same 24 px radius. The collapsed detached pill keeps its
semicircular ends at `min(w, h) / 2` (21 px at the default 42 px thickness) because
24 px cannot fit across a 42 px height; the 24 px applies to the expanded state.

## UI: MultiEffect masks instead of Qt5Compat OpacityMask

The following files replace `OpacityMask` (Qt5Compat `ShaderEffectSource`, which
rasterizes at 1x and blurs small text under fractional scaling) with Qt6
`MultiEffect` masks (`maskEnabled`, `maskSource`, `maskThresholdMin: 0.5`,
`maskSpreadAtMin: 1`) plus a hidden `layer.enabled` mask `Rectangle`:

- `Modules/Sidebars/Dashboard/notifications/NotificationItem.qml`
- `Modules/Sidebars/Dashboard/notifications/NotificationList.qml` (mask removed;
  uses parent `Rectangle` radius + `clip` instead)
- `Modules/Keystone/DashboardContent/DashboardWeatherCard.qml`
- `Modules/Keystone/WeatherContent/WeatherMapCard.qml`
- `Modules/ControlCenter/LocationPicker.qml`
- `Modules/ControlCenter/LocationPickerWindow.qml`
- `Modules/SystemCards/SystemNetworkCard.qml`
- `Modules/SystemCards/SystemStorageCard.qml`
- `Modules/SystemCards/ExpressiveMetricTile.qml`
- `Widgets/common/SearchSelectMenuField.qml`
- `Modules/Lock/Cards/MediaCard.qml` (cover mask kept as `OpacityMask`; both imports
  remain)

Masks that only wrap images/graphics (not text) are unchanged.

## Control Center: remove macOS-style window controls

The settings window's traffic-light controls are removed:

- Deleted `Modules/ControlCenter/SettingsWindowControls.qml`.
- `Modules/ControlCenter/ControlCenterWindow.qml` drops the controls, the
  `minimizeWindow()` Niri path, and the `Clavis.Niri` import; the search slot and
  side margin no longer reserve space for them.
- `Modules/ControlCenter/ThemePage.qml` removes the "Settings window" section and
  its "Window controls" left/right choice.
- `Services/PersonalizationConfig.qml` removes `settingsWindowControlsSide` and its
  setter and serialization.
- `Common/generated/SearchCatalog.js` drops the `theme.section.settings-window`
  entry and its title case.
- `i18n/clavis_{en_US,zh_CN,zh_TW}.ts` drop the removed strings and add the
  `Lyrics` context (`Invalid player lyrics`).

## Wallpaper: remove the awww desktop backend

The optional awww desktop-wallpaper backend is removed so desktop and overview
wallpapers are rendered only by Clavis' own Quickshell surfaces (single source,
no fallback):

- Deleted `Services/AwwwWallpaperService.qml` and
  `Common/functions/AwwwCommand.js`.
- `Services/PersonalizationConfig.qml` drops `desktopWallpaperBackend`, the six
  `awwwTransition*` properties and their setters/normalizers, and the serialized
  `wallpaper.desktopBackend`/`wallpaper.awww` fields; `needsWallpaperMigration`
  no longer tests them. Old config keys are ignored on load.
- `Services/WallpaperService.qml` drops `canUseAwww`,
  `setDesktopWallpaperBackend`, and the awww change handlers;
  `Common/functions/WallpaperSource.js`'s `supported()` loses its backend
  argument.
- `Modules/ControlCenter/WallpaperPage.qml` removes the backend selector, the
  awww transition/FPS/step controls, and all `desktopUsesAwww` gating.
- `Modules/Wallpaper/DesktopWallpaper.qml` always renders (no
  `quickshellContentVisible` hide); `Services/WallpaperSceneService.qml`,
  `Services/WallpaperPaletteSession.qml`, and `Services/SpotlightCatalog.qml`
  drop their awww branches.
- `tests/qml/tst_WallpaperMathAndAwwwCommand.qml` becomes
  `tests/qml/tst_WallpaperMath.qml` (awww command tests removed; parallax math
  kept).
- `packaging/dependencies.json`, `docs/dependencies.md`, and
  `docs/wallpaper-backends.md` drop the `awww` package and backend docs.

## M3Shapes: build and ship a fixed source snapshot

M3Shapes is bundled under `third-party/m3shapes/` at upstream commit
`8a6fe8961749887d677700b6508e0c9249968b7e` (Apache-2.0). The geometry, morphing,
renderer and shader sources are unchanged; Clavis supplies the CMake integration.
The module is built and installed as `Clavis.M3Shapes`, and all consumers use that
URI so the package can coexist with a system `M3Shapes` installation.

`packaging/dependencies.json` drops the external `qt6-m3shapes-git` dependency
and includes the bundled sources in release archives. Existing CI builds them
through the top-level CMake entry; package checks require the new module files
and license. `scripts/dev/check.sh` treats snapshot changes as native changes,
and QML lint requires the generated `Clavis/M3Shapes` module.

## Brand icons: Simple Icons font for shortcut keycaps

The Super-key logo in `Modules/ControlCenter/ShortcutKeycap.qml` is no longer an
SVG image with a `MultiEffect` colorization pass. It is rendered from the bundled
Simple Icons 16.40.0 font (`assets/fonts/simple-icons/SimpleIcons.ttf`, CC0-1.0):

- `Common/BrandSymbols.js` maps each `superKeyStyle` to a Simple Icons code point;
  unknown styles fall back to the existing text label.
- `Common/Fonts.qml` loads the font with a `FontLoader` and exposes
  `Fonts.simpleIcons` / `Fonts.simpleIconsAvailable`; the logo only renders when
  the font loaded, otherwise the text label is used.
- The `windows` style is removed from `PersonalizationConfig.superKeyStyles`
  because Simple Icons has no Windows brand icon; a saved `windows` value falls
  back to `text`.
- `scripts/check-package.py` requires the bundled brand font in `clavis-shell`,
  and `docs/dependencies.md` records it as a build-time bundled resource.

## Removed unused icon assets

- `assets/icons/keyboard/` (arch/linux/ubuntu/debian/fedora/nixos/linuxmint/
  gentoo/steam/apple/googlechrome/windows SVGs, their MIT/CC0 licenses, README).
- `assets/icons/{lock,next,pause,play,previous}.svg` and the unreferenced
  `Components/SvgIcon.qml` that pointed at them.

## Packaging and CI

- `packaging/dependencies.json`, `packaging/arch/PKGBUILD.in`, and
  `packaging/systemd/user/clavis-shell.service` point `repository`/`url`/
  `Documentation` at `wxmyyds/quickshell`.
- `install.sh` uses a single `repository='wxmyyds/quickshell'` variable for both the
  GitHub API and release download URLs.
- `scripts/install/arch.py` queries package names with `pacman -Qqp` instead of
  `pacman -Qp --print-format %n` (the latter is rejected by pacman and blocked
  `pacman -U`). `tests/test_installer.py` mirrors this and restricts its curl
  fixture to this fork's exact URLs.
- `docs/installation.md` points the one-command and dry-run snippets at this fork.
- `.github/workflows/check.yml` adds `workflow_dispatch` and uploads the tested
  Arch package (excluding `-debug`) as the `arch-package` artifact.
  `scripts/ci/arch.sh` moves built packages into `.packaging/packages` instead of
  deleting them, keeping `SHA256SUMS` free of local build outputs.
  `docs/releasing.md` documents the artifact.
- Formal Release runs also include the tested non-debug `.pkg.tar.zst` in the
  release artifact and `SHA256SUMS`. Publishing requires the binary filename to
  match the date version, pkgrel and architecture. `arch-cloud-pkgs` can consume
  the precompiled Clavis release; source assets and the source-build installer
  remain available.

## Documentation and process

- `README.md` adds the maintained-fork note, the Cirrus lyrics setup, and the
  "Local patches" section describing the sidebar blur workaround.
- `AGENTS.md` rewords the lyrics ownership (player-provided lyrics, Cirrus socket
  v1, display-only) and states that this fork's build/test/packaging/release run
  through GitHub Actions rather than on the development machine. It also requires
  reading this fork's docs and affected code plus the upstream change before
  syncing or merging any upstream commit.

## Icons: uniform filled Rounded glyphs through MaterialSymbol

All Material Symbols icons render filled by default and use the Rounded family.
Bypassing `Components/MaterialSymbol.qml` with a bare `Text` plus
`font.variableAxes` produced blank glyphs in the running GPU scene graph even
though the font, ligatures, and variable axes were valid, so every icon now goes
through that shared component:

- `Components/MaterialSymbol.qml` defaults `fill` to `1`; `Widgets/common/`
  `IconButton`, `SettingsRow`, `BarLabelButton`, `BarCircularButton`, and
  `ButtonLabel` default `iconFill` to `1`.
- The 26 bare `Text` Material Symbol icons in media covers, notifications, lock,
  region selection, weather cards, and the media control bar / play-pause /
  `ArcGauge` centre icons were converted to `MaterialSymbol` (`font.family` +
  `font.pixelSize` + `font.variableAxes` -> `iconSize` + `fill`, adding
  `import qs.Components`). No bare `Text` renderers remain.
- Dual-state icons keep a state-driven fill: open/selected = filled, off/unselected
  = outlined. `QuickToggleButton` exposes an `iconFill` (default
  `toggled ? 1 : 0`) so pure action buttons (the Quick Settings `settings`,
  `restart_alt`, `power_settings_new` header buttons) pass `iconFill: 1` while the
  toggle grid and `edit` button stay state-driven. `QuickMaterialSlider` and the
  status `fill: ... ? 1 : 0` expressions are otherwise unchanged.
- Network glyphs use `settings_ethernet` for wired (replacing `lan`) in
  `Common/functions/SystemFormat.js`, `NetworkPage.qml`, `NetworkContent.qml`, and
  the Quick Settings `iconForType("network")` triple-state; the "limited
  connection" `report` icon uses `colOnSurface` instead of the error color.

## Quick Settings: per-slider cards

`Modules/QuickSettings/QuickSliders.qml` is now a `ColumnLayout` that wraps each of
brightness, sound, and microphone in its own card instead of one outer
`Rectangle`. The card lives in the new `Modules/QuickSettings/QuickSliderCard.qml`
(`colLayer1` `Rectangle`, `rounding.normal`, `contentSpacing`/`verticalPadding`/
`horizontalPadding`, default `content` alias into an inner `ColumnLayout`); the
removed shared card padding is provided per card so slider spacing matches the
previous layout.

## Quick Settings: scrolling toggle subtitles and pixel-snapped corners

`Widgets/common/ScrollingLabel.qml` gains a `scrollMsPerPixel` (default `35`)
feeding both marquee durations. The expanded toggle subtitle uses a
`ScrollingLabel` (`scrollMsPerPixel: 20`) instead of an elided `Text`, so long
connection names scroll.

`Widgets/common/QuickToggleButton.qml` snaps its corner radius (resting, pressed,
and the expanded `iconBackground`) to the device pixel grid via
`Math.round(value * Screen.devicePixelRatio) / Screen.devicePixelRatio`. Without
this, radii such as 23 px (selected squircle) and 17 px (pressed / icon
background) land on a half device pixel at 1.5x, and GPU antialiasing renders the
corners soft and uneven; snapping keeps the four corners symmetric, crisp, and
consistent across scale factors.

## Material 3 Expressive migration (first pass)

The project now targets Material 3 Expressive. `docs/md3e-guidelines.md` is the
single source for shape, elevation, color, motion and shared components; the
older `docs/system-monitor-material3-audit.md` is kept as a historical M3
snapshot only.

- Grouped rows now take their radii from `Appearance.rounding.group` (16) and
  `Appearance.rounding.seam` (4) instead of the duplicate `Metrics.corner*`
  scale, which is removed. The grouped-row engine (`SegmentedColumn`),
  `SettingsRow`, `SliderRow`, `SettingsSection`, `SidebarSection` and
  `CollapseArea` all reference the single scale.
- `SettingsRow`, `SliderRow`, `CollapseArea` and `SidebarFlickable` motion now
  reads `Appearance.animation.expressive*` instead of literal `180/220/280` ms
  `OutCubic` values.
- `Appearance.elevation` centralizes the rectangular shadow constants used by
  `StyledRectangularShadow`.
- Replaced hardcoded `Metrics.cornerM/L` literals with `Appearance.rounding`
  roles across Control Center, Launcher and Lock cards, and removed the now
  unused `QuickSliderCard.qml`.

## Material 3 Expressive: list rows and dropdown menus

This pass rebuilds the shared list rows and every dropdown menu on the
androidx Material 3 Expressive `ListItem` / `DropdownMenuPopup` contracts,
centralised as `Appearance.list` and `Appearance.menu`. KernelSU's
`ExpressiveMenu` / `SegmentedList` is the visual reference (not the MIUIX set).

- `Appearance.list` holds the list-item geometry: `oneLineHeight` 56,
  `twoLineHeight` 72 (touch-sizing `ListItem`), `leadingSpace`/
  `trailingSpace` 16, `betweenSpace` 12, `top/bottomPadding` 10,
  `leadingIconSize` 24 and `leadingSlot` = the icon box.
- `SettingsRow` and `SliderRow` drop the circular icon container and reserve a
  leading slot only when the row has an icon, so an icon-less row's title starts
  at the icon edge (16dp) rather than at the icon rows' text column. Titles use
  `bodyLarge`/Medium (single line) or `bodyMedium` (with `supportingText`);
  supporting text is 12sp.
- A trailing `SearchSelectMenuField` renders its value as plain highlighted text
  only — no arrow, no box, no underline — right-aligned so it lines up with a
  trailing switch. `SettingsRow` activates the whole row: a click anywhere opens
  the trailing dropdown anchored at the click point, or toggles a trailing
  `StyledSwitch` (new `isStyledSwitch` marker + `activate()`); internal controls
  keep their own hit areas, so pressing the switch or value never double-fires.
- `SearchSelectMenuField` opens its popup from the actual click position
  (`toggleMenuAt`) and clamps to the bounds, and its motion matches the
  `DropdownMenuPopup` token: whole-surface scale 0.8 -> 1 with the anchor corner
  as the transform origin (`calculateTransformOrigin`), opacity 0 -> 1. Duration
  is spring-derived (`Appearance.menu.open*/close*Duration`, 220/110ms open,
  160/90ms close), because the generic 350/150ms bezier token feels too slow.
- `Appearance.menu` also centralises the surface (`surfaceColor` =
  `surfaceContainerLow`), selected `tertiaryContainer`/`onTertiaryContainer`
  roles, 16dp group corner, 44dp item min height, item/selected radii and inset;
  `StyledMenu`, `StyledMenuItem`, `SplitMenuButton`, `TrayMenu`,
  `DockFilePopup`, `DockFolderMenu` and `SortableMultiSelectField` read these
  instead of literal radii/colors. Menu popups pivot their scale from the anchor
  side (button bottom-right for `SplitMenuButton`, tail side for the dock bubble).
- `CloudProviderIcon` leading delegates (`CloudRemoteManagerWindow`,
  `CloudRemoteWizard`) shrink from `iconL` to `iconM` to fit the 24dp slot.
- `docs/md3e-guidelines.md` gains the list-row geometry and dropdown-value
  sections and the updated menu motion timing.

## Material 3 Expressive: color roles and spec-2025 generation

Colour parity with InstallerX-Revived's MD3E set was measured end to end and is
now reproduced from source.

- **Role alignment** (`Appearance.colors`, `ControlCenterWindow`, `SettingsRow`,
  `SliderRow`): the page/window backdrop is `surfaceContainer` (`colLayer0Base`
  now points at `m3surfaceContainer`, so light mode is the tinted pink surface,
  and the Control Center window/body both show it). Unselected list
  rows/group containers are **solid** `surfaceBright` (`colLayer3Base` ->
  `m3surfaceBright`, `colLayer3` no longer a 10% overlay on the backdrop), so
  light-mode rows read near-white against the pink page. Disabled rows/sliders
  use `0.38` opacity, not `0.45`, matching the `ListItem` disabled spec. Card,
  selected (`primaryContainer`/`onPrimaryContainer`), text and icon roles
  already matched InstallerX. Dark and light are both generated; there is no
  separate hand-tuned light palette.
- **Why the generator changed**: the same image, run through matugen 4.2, is
  byte-identical to material-color-utilities `SPEC_2021` (18/18 roles) but does
  not match InstallerX, which defaults to `SPEC_2025`; no matugen scheme
  reproduces 2025 (best 1/18). The native engine reproduces the official
  2021/2025 result directly.
- **Native color engine**: `third-party/material-color-utilities/` bundles the
  upstream C++ library plus a C++ port of the official TypeScript 2021/2025
  dynamic-color specs (upstream `5b3618b1`, Apache-2.0). CMake builds it into
  the `clavis-mcu` executable. Image decode (`QImageReader`) -> Celebi quantize
  -> official MCU `Score` for the seed -> `cirrus::DynamicScheme` roles. The
  `mcu_color_tests` unit test compares every role against the official
  JavaScript build across seeds/specs/modes (one-channel rounding allowed).
- **Generation wiring**: `scripts/theme/generate_theme_colors.sh` runs
  `clavis-mcu` once per generation to write `colors-light.json` and
  `colors-dark.json` from a single seed, then renders external templates
  (btop/cava/kitty/yazi, user templates) through the same engine. `--spec
  2021|2025` selects the color spec; `ThemeService` passes the resolved value
  from `PersonalizationConfig.effectiveColorSpec()`. `matugen`,
  `python-materialyoucolor` and the previous Python generator are removed.
