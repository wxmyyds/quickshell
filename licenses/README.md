# Third-party sources

## Documentation rules

`DOC_WRITING_RULES.md` is reproduced from
[wxmyyds/DiscordAutoTranslate](https://github.com/wxmyyds/DiscordAutoTranslate/blob/1d13509c53ef399858575e37fdb75e0f331fe11b/DOC_WRITING_RULES.md)
under the [MIT license](DiscordAutoTranslate-MIT.txt).

## Animated Weather Cards

Source: [Animated Weather Cards](https://codepen.io/ste-vg/pen/GqaZbo) by Steve Gardner.
The current-weather animation at the top of Clavis's sidebar weather view
recreates the original web project's visuals and animation in Qt/QML.

The original project is licensed under MIT. [AnimatedWeatherCards-MIT.txt](AnimatedWeatherCards-MIT.txt)
preserves the complete license and copyright notice verbatim from the downloaded
CodePen project's `LICENSE.txt`.

## Zen Browser

Source: [Zen Browser / zen-browser/desktop](https://github.com/zen-browser/desktop),
local checkout commit `412731f37e567223097101d9fae9f9d364708b6b`.

| Upstream file | Clavis adaptation |
| --- | --- |
| `src/zen/spaces/ZenGradientGenerator.mjs` | `Common/functions/ZenPalette.js`: color-position math, harmony relations, primary identity and Linux opaque background semantics; `assets/shaders/zen-palette.frag`: layered gradients |
| `src/browser/base/content/zen-panels/theme-picker.inc` | `Common/functions/ZenPalette.js`: all 41 presets across five pages, including positions, algorithms, lightness and type; `Modules/ControlCenter/ZenPaletteEditor.qml`: editor controls |
| `src/zen/spaces/zen-gradient-generator.css` | `Modules/ControlCenter/ZenPaletteEditor.qml`: dotted editing pad, primary/secondary dots, preset pagination, opacity range and 16-position grain control |
| `src/zen/common/styles/zen-browser-ui.css` | `assets/shaders/zen-palette.frag` and `Modules/Wallpaper/ZenPaletteRenderer.qml`: screen-blended background layers and ordinary alpha grain overlay |

These files retain the upstream MPL notice. The complete license is in
`ZenBrowser-MPL-2.0.txt`. No file-level “Incompatible With Secondary Licenses”
notice was found in the adapted sources. Exhibit B in the full license is a
notice template, not such a designation of these files. No separate license
was found for these source files. No Zen artwork, logos, or grain bitmap is
copied; the shader implements independent, deterministic monochrome grain.

The modified files and their additions are initially distributed under both
MPL-2.0 and GPL-3.0-or-later as part of the Clavis Larger Work, pursuant to MPL
section 3.3. Recipients may use these files under either license. See Mozilla's
[MPL-in-GPL developer guidelines](https://www.mozilla.org/en-US/MPL/2.0/combining-mpl-and-gpl/).
The existing GPL code is reused through component interfaces, not copied into
the MPL files. Clavis configuration, draft lifecycle and backend services remain
under the project's original license.

Adaptations replace browser DOM/events with QML, normalize editor positions on a fixed 380px square color plane (the upstream
nominal panel width), independent of browser padding and live QML geometry,
make secondary positions and RGB derived state, fix secondary dragging and
primary selection, canonicalize the upstream `float` preset spelling to
`floating`, and keep theme selection local to the wallpaper. The desktop uses
an opaque base following the global Clavis theme, using Zen’s light/dark base
colors instead of browser platform transparency. Palette data and presets do not
select or change the global theme.
Save/cancel, per-output scopes and external theme generation belong to Clavis.

QML/JS and GLSL source are installed with the shell. The shader is compiled by
`qt_add_shaders` in `core/plugin/runtime/CMakeLists.txt` into the existing
`Clavis.Runtime` module at `qrc:/clavis/shaders/zen-palette.frag.qsb`; normal
CMake source distributions include that build recipe. No reference checkout
is needed to build, test, install or run Clavis. This port does not imply Zen
Browser endorsement.

## Caelestia media cover

Source: [Caelestia Shell](https://github.com/caelestia-dots/shell), local checkout
commit `20e625d6bf1a9d0bb7625a4bb814797d187b075d`.

`Modules/Keystone/MediaContent/CaelestiaCover.qml` adapts
`modules/dashboard/media/CoverVisualiser.qml` and
`components/widgets/CoverArt.qml`: the rotating nine-sided Cookie mask and
spectrum bars that follow its outline. Clavis uses its own audio service and
color tokens, pools peaks from the full spectrum into 36 bars with a linear
response, and uses 4-pixel strokes with a 2–20 pixel amplitude range. It releases
audio acquisition while hidden or paused. The cover
scales with the media layout and uses Clavis's missing-art placeholder.

The upstream GPL-3.0 license is preserved in
[caelestia-shell-GPL-3.0.txt](caelestia-shell-GPL-3.0.txt). The shape is supplied
by the bundled M3Shapes module described below.

## CAVA spectrum core

Clavis embeds the [CAVA core](https://github.com/karlstav/cava/tree/15f89867908fa66baaaec8d4b9a2d684a329a0fb)
in its audio spectrum module and links against the system FFTW library. [Cavacore-MIT.txt](Cavacore-MIT.txt)
preserves the copyright notices from the upstream license and core header.

## M3Shapes and Cookie Clock

[M3Shapes](https://github.com/soramanew/m3shapes) is bundled in
`third-party/m3shapes/` at commit `8a6fe8961749887d677700b6508e0c9249968b7e`.
The upstream `include/` and `src/` (geometry, morphing, QML renderer and shaders)
are copied unchanged. Clavis supplies the CMake integration and registers the
module under `Clavis.M3Shapes` to coexist with external `M3Shapes` installations.
The upstream Apache-2.0 license is preserved in that directory and installed as
`M3Shapes-Apache-2.0.txt` with Clavis's other third-party notices.

## Material Color Utilities

[Google material-color-utilities](https://github.com/material-foundation/material-color-utilities)
is bundled in `third-party/material-color-utilities/` at commit
`5b3618b16fdc3825e21d5679bafd144662088ea1`. It contains the upstream C++
library (`cpp/`, minus upstream tests) and a C++ port of the official TypeScript
2021/2025 dynamic-color specs (`cirrus/`). Clavis builds it into the
`clavis-mcu` executable; the vendored directory keeps its own CMake integration.
The upstream Apache-2.0 license (including the Google copyright notice) is
preserved in that directory and installed as
`MaterialColorUtilities-Apache-2.0.txt` with Clavis's other third-party notices.

The retained `Modules/SystemCards/CookieClock/` QML geometry and presentation
adaptations from end-4/dots-hyprland remain covered by
`end-4-dots-hyprland-GPL-3.0.txt` and their source notices. They consume the
bundled `Clavis.M3Shapes` API.

## Meteocons

Source: https://github.com/basmilius/meteocons, MIT © Bas Milius.
The release bundles `@meteocons/svg@0.1.0` and `@meteocons/lottie@0.1.0` from npm.
Their URLs and SHA-256 hashes are pinned in `packaging/dependencies.json`.
The npm archives omit the license text; `Meteocons-MIT.txt` supplies it.
