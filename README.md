# Clavis Shell

Clavis is a desktop shell for [Niri](https://github.com/niri-wm/niri), built with
[Quickshell](https://quickshell.org/), QML and native Qt modules. It brings desktop panels,
quick settings, notifications, a launcher, media controls and a lock screen into one session.
This [maintained fork](docs/fork-changes.md) is based on
[StatIndet/quickshell](https://github.com/StatIndet/quickshell).

## Getting started

- [Install on Arch Linux](docs/installation.md) or inspect [dependencies](docs/dependencies.md).
  The single `clavis-shell` package includes the backends. Installing it alone does not enable
  services, grant device access or change Niri configuration.
- [Configure shortcuts and IPC](docs/ipc.md), [Spotlight](docs/architecture/spotlight-search.md)
  and [clipboard history](docs/architecture/clipboard.md). Check [configuration ownership](docs/architecture/config-isolation.md)
  before enabling a Niri integration.
- [GitHub Releases](https://github.com/wxmyyds/quickshell/releases) provide the package and verified
  source assets. [arch-cloud-pkgs](https://github.com/wxmyyds/arch-cloud-pkgs) republishes the binary.

For Cirrus lyrics, enable **向其他程序提供播放状态 (私货)** in Cirrus. Other players can supply
MPRIS `xesam:asText`. [Lyrics](docs/architecture/runtime-compatibility.md) follow playback and are
read-only. Clavis does not search the web or local files for missing lyrics.

## Contributing

Start with the [development guide](docs/development.md), [contributor rules](AGENTS.md) and
[documentation rules](DOC_WRITING_RULES.md). See [validation](docs/development-checks.md) for test
expectations and [releasing](docs/releasing.md) for the publishing process.

## Acknowledgements

Clavis takes inspiration from and integrates ideas or components from projects including:

- [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland)
- [Zen Browser](https://github.com/zen-browser/desktop) — palette algorithms and editor; see [source and license mapping](licenses/README.md).
- [DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell)
- [Caelestia Shell](https://github.com/caelestia-dots/shell)
- [qml-niri](https://github.com/imiric/qml-niri)
- [Breezy Weather](https://github.com/breezy-weather/breezy-weather)
- [Animated Weather Cards](https://codepen.io/ste-vg/pen/GqaZbo) by Steve Gardner — the current-weather animation at the top of the sidebar weather view is a Qt/QML recreation of this web project. The original is licensed under MIT; see the [full license and copyright notice](licenses/AnimatedWeatherCards-MIT.txt).
- [m3shapes](https://github.com/soramanew/m3shapes) — bundled as `Clavis.M3Shapes`; see [source snapshot and build integration](third-party/m3shapes/README.md).

## License

See [LICENSE](LICENSE) and the [third-party notices](licenses/README.md).
