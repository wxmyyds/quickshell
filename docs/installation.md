# Arch installation

Clavis targets Arch-compatible x86_64 systems. Each [GitHub Release](https://github.com/wxmyyds/quickshell/releases)
provides one `clavis-shell` package with the native backends and opt-in access tools. `clavis` is
an unrelated AUR package. See [dependencies](dependencies.md) for the default installation profile.

## One command

```bash
curl -fsSL https://raw.githubusercontent.com/wxmyyds/quickshell/main/install.sh | bash
```

Run as the desktop user, not root. Bash, curl, coreutils and sudo are prerequisites.
The entry point reads GitHub's latest release and checks its date tag. It downloads the installer
and verifies it against the release's SHA-256 list. HTTPS and the repository are the trust boundary;
checksums detect corruption, not compromise of the repository. An invalid or incomplete release
stops installation; Clavis does not silently switch to an older release or an AUR package.

The installer bootstraps Python if needed. Review the Arch system upgrade (`pacman -Syu`) and
package transactions. If a dependency is unavailable from configured repositories, the installer
may build it from the AUR as your user. No AUR helper is required. To build
or update Clavis, the installer verifies the selected release's source and Arch packaging files
before building that package. An installed Clavis version at least as new is retained.

To inspect the requested packages without installing:

```bash
curl -fsSL https://raw.githubusercontent.com/wxmyyds/quickshell/main/install.sh | bash -s -- --dry-run
```

Dry-run makes no package, service, policy or installer-state changes. Without Python it shows only
the bootstrap requirement and default dependency preview. The full installer requests the required
packages and the [default optional features](dependencies.md), respecting supported providers already
installed. It does not rewrite Niri configuration, change PATH or restart running processes.

## Explicit choices

The installer reads prompts through `/dev/tty`, including when stdin comes from curl.
The two device access prompts default to **no** (`[y/N]`). The three service prompts default to `[Y/n]`:

- Keyboard access: grants access to whole matching evdev keyboard nodes, including raw
  keystrokes, to active local users. This is broader than reading lock LEDs.
- CPU power access: grants `cap_dac_read_search` to the narrow `/usr/lib/clavis/clavis-cpu-power` helper only.
  Ordinary CPU usage does not need it; protected RAPL energy sensors may.
- Enable Clavis Shell with the Niri user service.
- Enable the separate clipboard-history watcher with the Niri user service.
- Start both services now, if `niri.service` is active, independently of the autostart choices.
  Active services are not restarted.

For unattended use every choice must be explicit:

```bash
curl -fsSL https://raw.githubusercontent.com/wxmyyds/quickshell/main/install.sh | bash -s -- \
  --non-interactive \
  --keyboard-access=no --power-access=no \
  --enable-shell=no --enable-clipboard=no --start-now=no
```

`--non-interactive` also accepts pacman transactions without prompting. There is no general
`--yes` that grants permissions. `no` skips new authorization/activation; it does not revoke
an existing administrator policy or disable an existing service. With both enablement choices
and immediate start set to `no`, the installer skips user-manager reload and activation.
Repeated interactive installations preserve existing system policies and service enablement.
Saved user choices never grant or restore device access. Choices are saved under
`$XDG_STATE_HOME/clavis/installer/choices.json`
(default `~/.local/state/clavis/installer/choices.json`). Invalid state files are preserved for manual review.

The package ships an inactive rule template and an administrator tool. After installation,
use only the commands for the access you want to grant or revoke:

```bash
sudo clavis-access keyboard enable
sudo clavis-access keyboard disable
sudo clavis-access power enable
sudo clavis-access power disable
```

The keyboard option links the template into /etc/udev/rules.d without replacing existing
rules. Reconnect the keyboard or log in again to refresh device access. CPU power access
is restored on package upgrade only with the root-owned /etc/clavis-cpu-power.enabled
marker. Removal cleans up Clavis-managed grants; other policies, existing ACLs and open
descriptors may continue to grant access.

## Existing installations and sessions

See the [Arch package layout](architecture/install-layout.md). User configuration remains in XDG
locations. Before replacing `key-cli`, `clavis-keyboard-access` or `clavis-cpu-power-access`, review
reverse dependencies and grants. These packages conflict with `clavis-shell`. The installer stops
rather than removing them; Python bootstrap may already have run. Migrate interactively without
forcing overwrites or bypassing dependency checks. The `key` command remains a compatibility link.

User QML, older commands on PATH, import overrides and user-service drop-ins can take precedence
over the package. The installer reports conflicts and skips unsafe activation. A nonzero result
can therefore mean that the package is installed but the services were not activated. Review the
reported stage and resolve the conflict before retrying. Installed packages remain pacman-owned.

Enabled units take effect at the next Niri user session if none is active. The installer does
not start Niri, NetworkManager, Bluetooth or an audio server. Use `clavis-ctl doctor --json` to
check the environment; unavailable hardware or access may affect only some features.

## Manual installation and upgrades

The one-command installer builds from source. Alternatively, verify the precompiled x86_64
`.pkg.tar.zst` against the release's `SHA256SUMS` and install it with pacman once its runtime
dependencies are available. Installing the package alone does not enable services or grant device
access. Rerun the installer to pick up new Clavis releases; use pacman for removal and the
appropriate package tools to update third-party dependencies.
