# Arch installation

Clavis targets Arch-compatible x86_64 systems. One [GitHub Release](releasing.md) provides
one `clavis-shell` package with all native backends and opt-in access tools. `clavis` is an unrelated AUR package.
First-party packages do not require AUR registration. Third-party dependencies
such as `libcava` still require access to AUR. M3Shapes is bundled and built with Clavis.

## One command

```bash
curl -fsSL https://raw.githubusercontent.com/wxmyyds/quickshell/main/install.sh | bash
```

Run as the desktop user, not root. Bash, curl, coreutils and sudo are prerequisites.
The raw entry point selects the latest completed date release, downloads its installer,
and verifies its SHA-256 against that release's checksum list. HTTPS and the repository
are the trust boundary; the checksum detects corruption, not compromise of that repository.
The complete verified installer runs only after the download succeeds. It bootstraps Python
if absent, then installs official dependencies and builds source packages as your user.
Clavis and all its native backends use the exact release that generated the installer.
An unavailable, incomplete or incompatible release stops installation without falling back to AUR.
The installer verifies `PKGBUILD`, `.SRCINFO`, the source archive and `clavis-shell.install` against that release's `SHA256SUMS` before resolving build dependencies or running makepkg.
GitHub serves the hidden `.SRCINFO` asset as `default.SRCINFO`; the installer verifies it
against the `.SRCINFO` checksum and stores it under its Arch filename.
The installer builds one first-party package regardless of access choices.
No AUR helper is required. The installer directs makepkg outputs to its temporary work
folder even when a shared `PKGDEST` is configured. A predicted debug package may be
absent when there are no debug symbols; missing regular outputs still stop installation.
Pacman owns installed files and handles removal and upgrades.
The initial `pacman -Syu` keeps Arch synchronized; review its normal transaction prompt.

To inspect the requested packages without installing:

```bash
curl -fsSL https://raw.githubusercontent.com/wxmyyds/quickshell/main/install.sh | bash -s -- --dry-run
```

Without Python, dry-run prints the bootstrap requirement and package requests without installing it.
The installer includes the full optional-feature profile from [dependencies](dependencies.md).
Existing dependency providers are retained. It does not replace drivers or audio services,
write Niri configuration, set PATH, remove source installations, or restart running processes.
AUR `PKGBUILD` files execute code as your user; their checksums protect upstream source integrity.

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
(default `~/.local/state`). Invalid state files are preserved for manual review.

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

System files are installed under `/etc/xdg/quickshell/clavis`, `/usr/lib/qt6/qml/Clavis`,
and `/usr/lib/systemd/user`. User configuration remains in the existing XDG locations.
User QML, executables earlier on PATH, QML import overrides and user service drop-ins can
select an older installation. The installer reports overrides and skips activation. Review
these paths and existing service ExecStart settings before switching installations.

The previous `key-cli` package owns the clipboard unit and the `key` command. The new base
package conflicts with it; the installer stops before making package changes if it is present.
The former `clavis-keyboard-access` and `clavis-cpu-power-access` packages also conflict.
Review reverse dependencies and old grants first. Use an interactive pacman
transaction for the verified replacement packages; never force an overwrite or bypass dependency
checks. Re-select only the policies you need. The new `key` is a compatibility link to
`clavis-ctl` for existing bindings. No user configuration is rewritten.

If no Niri user session is active, enabled units take effect in the next such session.
The installer never starts Niri, NetworkManager, Bluetooth or an audio server. It reports
session prerequisites and `clavis-ctl doctor --json`; missing hardware/authorization may leave
specific features unavailable while ordinary metrics continue working.

A failed step returns nonzero and identifies the stage. Successfully installed packages
remain pacman-owned; fix the reported cause and rerun. There is no application rollback
manager. For manual installation, build third-party dependencies as needed, then download and
verify the GitHub Release assets for `clavis-shell`.
Clavis releases include a precompiled x86_64 `.pkg.tar.zst` covered by `SHA256SUMS`;
install it with pacman once its runtime dependencies are available. Source archives
and Arch metadata remain available for building with makepkg as an ordinary user.
The one-command installer continues to use that source-build path.
Installing the package alone never grants the two optional access policies or enables
user services. Rerun the one-command installer to discover new first-party releases; installed
versions at least as new as the selected release are retained. Pacman handles removal, and
pacman/AUR tooling handles third-party updates. No application updater or background polling is added.
