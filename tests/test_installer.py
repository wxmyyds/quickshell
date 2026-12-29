"""Installer contracts: prompts, package choices, integrity and service boundaries."""

import argparse
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("arch_installer", ROOT / "scripts/install/arch.py")
installer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(installer)
DATA = json.loads((ROOT / "packaging/dependencies.json").read_text())


def args(**changes):
    values = {"dry_run": False, "non_interactive": True, **{key: "no" for key in installer.CHOICES}}
    return argparse.Namespace(**{**values, **changes})


class Terminal:
    def __init__(self, responses):
        self.responses = iter(responses)
        self.output = ""

    def write(self, value):
        self.output += value

    def flush(self):
        pass

    def readline(self):
        return next(self.responses, "")

    def close(self):
        pass


class ArchCommands:
    """Isolated process boundary for the package, service and device contracts."""

    def __init__(self):
        self.installed = set()
        self.transactions = []
        self.built = []
        self.missing_artifact = False
        self.active = set()
        self.enabled = set()
        self.activations = []
        self.reloads = 0
        self.clones = []

    def __call__(self, argv, **options):
        program, *args = argv
        status, output = 0, ""
        if program == "pacman" and args[0] in ("-T", "-Q"):
            name = args[1].split(">=")[0]
            status = 0 if name in self.installed else (127 if args[0] == "-T" else 1)
            if not status and args[0] == "-Q":
                output = f"{name} 2026.9.12-1"
        elif program == "pacman" and args[0] == "-Qqp":
            output = Path(args[1]).read_text()
        elif program == "vercmp":
            # This fixture only offers numeric date versions with an optional pkgrel.
            left, right = [tuple(map(int, v.replace("-", ".").split("."))) for v in args]
            if len(right) == 3:
                left = left[:3]
            output = str((left > right) - (left < right))
        elif program == "makepkg":
            destination = Path(options["env"]["PKGDEST"])
            packages = ["clavis-shell"]
            paths = [destination / f"{name}-2026.9.12-1-any.pkg.tar.zst" for name in packages]
            if "--packagelist" in args:
                # A predicted debug package need not contain any symbols or be written.
                paths.append(destination / "clavis-shell-debug-2026.9.12-1-any.pkg.tar.zst")
                output = "\n".join(map(str, paths))
            else:
                self.built.append(destination)
                for name, path in zip(packages, paths):
                    if not self.missing_artifact:
                        path.write_text(name)
        elif program == "sudo" and args[:2] == ["pacman", "-U"]:
            for path in args[2:]:
                if not path.startswith("-"):
                    name = Path(path).read_text()
                    self.transactions.append(name)
                    self.installed.add(name)
        elif program == "git" and args[0] == "clone":
            remote, destination = args[-2:]
            self.clones.append(remote)
            Path(destination).mkdir()
            (Path(destination) / ".SRCINFO").write_text(f"pkgbase = {Path(destination).name}\n")
        elif program == "systemctl":
            user = "--user" in args
            action, *rest = [arg for arg in args if not arg.startswith("-")]
            if action == "is-enabled":
                status = int(not user or rest[0] not in self.enabled)
            elif action == "is-active":
                status = int(not user or rest[0] not in self.active)
            elif user and action == "enable":
                self.enabled.update(rest)
            elif user and action == "start":
                self.activations.extend(rest)
                self.active.update(rest)
            elif user and action == "daemon-reload":
                self.reloads += 1
            elif action != "show":
                raise AssertionError(f"Unexpected service change: {argv}")
        elif program in ("/usr/bin/clavis-ctl", "/usr/bin/clavis-sysmon"):
            output = "[]"  # JSON, but not a valid doctor or metrics document.
        elif program == "ddcutil":
            raise subprocess.TimeoutExpired(argv, options["timeout"])
        elif program not in ("brightnessctl", "gsettings"):
            raise AssertionError(f"Unexpected external command: {argv}")
        result = subprocess.CompletedProcess(argv, status, output, "")
        if options.get("check"):
            result.check_returncode()
        return result


class InstallerContracts(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.host = ArchCommands()
        self.environment = {
            **os.environ,
            "HOME": str(self.root),
            "XDG_STATE_HOME": str(self.root / "state"),
            "XDG_CONFIG_HOME": str(self.root / "config"),
        }
        self.patch_environment = patch.dict(os.environ, self.environment)
        self.patch_environment.start()
        self.addCleanup(self.patch_environment.stop)

    def test_prompt_defaults_rejection_and_eof(self):
        self.assertTrue(installer.ask("Grant access?", Terminal(["\n"])))
        self.assertFalse(installer.ask("Grant access?", Terminal(["n\n"])))
        self.assertTrue(installer.ask("Grant access?", Terminal(["invalid\n", "yes\n"])))
        with self.assertRaisesRegex(ValueError, "Terminal closed"):
            installer.ask("Grant access?", Terminal([]))

    def test_noninteractive_requires_every_explicit_choice(self):
        operation = installer.Installer(args(power_access=None), DATA)
        with patch("subprocess.run", new=self.host), self.assertRaisesRegex(
            ValueError, "requires all five explicit choices"
        ):
            operation.select_choices()
        self.assertEqual(self.host.transactions, [])
        self.assertFalse((self.root / "state").exists())

    def test_previous_denials_are_retained_without_prompts(self):
        state = self.root / "state/clavis/installer/choices.json"
        state.parent.mkdir(parents=True)
        denials = dict.fromkeys(installer.CHOICES, False)
        state.write_text(json.dumps({"schemaVersion": 1, "choices": denials}))
        operation = installer.Installer(
            args(non_interactive=False, **dict.fromkeys(installer.CHOICES)), DATA
        )
        # An empty terminal would give EOF if the installer prompted again.
        with patch("io.FileIO", return_value=io.BytesIO()), patch("subprocess.run", new=self.host):
            operation.select_choices()
        self.assertEqual(operation.choices, denials)
        self.assertEqual(json.loads(state.read_text())["choices"], denials)

    def resolve_release(self, requirement, repeats=1):
        operation = installer.Installer(args(), DATA)
        operation.work = self.root
        responses, _ = self.release_fixture()
        with (
            patch("subprocess.run", new=self.host),
            patch("urllib.request.urlopen", new=lambda url, **kw: io.BytesIO(responses[url])),
        ):
            for _ in range(repeats):
                operation.resolve(requirement)

    def test_default_install_uses_system_fftw_without_external_cava(self):
        with patch("subprocess.run", new=self.host):
            requests = installer.Installer(args(), DATA).requests()
        self.assertFalse({"cava", "libcava"}.intersection(requests))
        self.assertIn("fftw", requests)

    def test_access_does_not_change_package_selection(self):
        for keyboard in ("yes", "no"):
            for power in ("yes", "no"):
                with self.subTest(keyboard=keyboard, power=power):
                    operation = installer.Installer(args(keyboard_access=keyboard, power_access=power), DATA)
                    operation.select_choices()
                    with patch("subprocess.run", new=self.host):
                        requests = operation.requests()
                    self.assertEqual([p for p in requests if p.startswith("clavis-")], ["clavis-shell"])
                    with patch.object(installer, "run") as invoke:
                        operation.apply_access()
                    self.assertEqual([call.args[0] for call in invoke.call_args_list], [
                        ["sudo", "/usr/bin/clavis-access", policy, "enable"]
                        for policy, value in (("keyboard", keyboard), ("power", power)) if value == "yes"
                    ])

    def test_saved_opt_in_cannot_grant_access(self):
        operation = installer.Installer(
            args(non_interactive=False, keyboard_access=None, power_access=None), DATA
        )
        operation.previous = {"keyboard_access": True, "power_access": True}
        with patch.object(installer, "open_terminal", return_value=Terminal([])), patch.object(installer, "run") as invoke:
            operation.select_choices()
            operation.apply_access()
        invoke.assert_not_called()

    def test_build_installs_single_package_once(self):
        self.resolve_release("clavis-shell", repeats=2)
        self.assertEqual(self.host.transactions, ["clavis-shell"])
        self.assertEqual(self.host.installed, {"clavis-shell"})
        self.assertEqual(self.host.built, [self.root / "clavis-shell"])

    def test_missing_non_debug_artifact_prevents_installation(self):
        self.host.missing_artifact = True
        with self.assertRaisesRegex(ValueError, "Missing package artifact"):
            self.resolve_release("clavis-shell")
        self.assertEqual(self.host.transactions, [])

    def release_fixture(self, base="clavis-shell", version="2026.9.12"):
        repository = DATA["releaseSources"][base]["repository"]
        tag = "v" + version
        url = f"https://github.com/{repository}/releases/download/{tag}/"
        archive = f"{base}-{version}.tar.gz"
        files = {archive: b"release source", "PKGBUILD": b"# fixture"}
        digest = hashlib.sha256(files[archive]).hexdigest()
        metadata = (
            f"pkgbase = {base}\npkgver = {version}\npkgrel = 1\n"
            f"source = {archive}::{url}{archive}\nsha256sums = {digest}\n"
        )
        for package in DATA["releaseSources"][base]["packages"]:
            metadata += f"pkgname = {package}\n"
        metadata += "install = clavis-shell.install\n"
        files["clavis-shell.install"] = b"# install fixture"
        files[".SRCINFO"] = metadata.encode()
        sums = "".join(
            f"{hashlib.sha256(content).hexdigest()}  {name}\n" for name, content in files.items()
        )
        responses = {
            url + ("default.SRCINFO" if name == ".SRCINFO" else name): value
            for name, value in files.items()
        }
        responses[url + "SHA256SUMS"] = sums.encode()
        payload = json.dumps({"tag_name": tag, "draft": False, "prerelease": False}).encode()
        for endpoint in ("latest", "tags/" + tag):
            responses[f"https://api.github.com/repos/{repository}/releases/{endpoint}"] = payload
        return responses, url

    def test_release_downloads_verified_inputs_and_reuses_source(self):
        operation = installer.Installer(args(), DATA)
        operation.work = self.root
        responses, url = self.release_fixture("clavis-shell")
        calls = []

        def download(address, **kwargs):
            calls.append(address)
            return io.BytesIO(responses[address])

        with patch("urllib.request.urlopen", new=download):
            base, path = operation.checkout("clavis-shell")
            self.assertEqual(operation.checkout("clavis-shell"), (base, path))
        self.assertEqual(len(calls), len(set(calls)))
        self.assertEqual(
            (path / "clavis-shell.install").read_bytes(), b"# install fixture"
        )
        self.assertEqual((path / "clavis-shell-2026.9.12.tar.gz").read_bytes(), b"release source")
        self.assertIn(url + "default.SRCINFO", calls)
        self.assertIn(url + "clavis-shell.install", calls)

    def test_release_failures_stop_before_build_and_never_fall_back_to_aur(self):
        for failure in (
            "download",
            "checksum",
            "missing",
            "unsafe",
            "version",
            "prerelease",
            "install",
        ):
            with self.subTest(failure=failure), tempfile.TemporaryDirectory(dir=self.root) as work:
                operation = installer.Installer(args(), DATA)
                operation.work = Path(work)
                responses, url = self.release_fixture()
                if failure == "checksum":
                    responses[url + "PKGBUILD"] += b"corrupt"
                elif failure == "missing":
                    responses[url + "SHA256SUMS"] = b""
                elif failure == "unsafe":
                    responses[url + "SHA256SUMS"] += ("0" * 64 + "  ../escape\n").encode()
                elif failure in ("version", "install"):
                    metadata = responses[url + "default.SRCINFO"]
                    changed = (
                        metadata.replace(b"pkgver = 2026.9.12", b"pkgver = 2026.9.13")
                        if failure == "version"
                        else metadata + b"install = missing.install\n"
                    )
                    responses[url + "default.SRCINFO"] = changed
                    responses[url + "SHA256SUMS"] = responses[url + "SHA256SUMS"].replace(
                        hashlib.sha256(metadata).hexdigest().encode(),
                        hashlib.sha256(changed).hexdigest().encode(),
                    )
                elif failure == "prerelease":
                    api = "https://api.github.com/repos/wxmyyds/quickshell/releases/latest"
                    responses[api] = json.dumps(
                        {"tag_name": "v2026.9.12", "prerelease": True}
                    ).encode()

                def download(address, **kwargs):
                    self.assertNotIn("aur.archlinux.org", address)
                    if failure == "download" or address not in responses:
                        raise OSError("download failed")
                    return io.BytesIO(responses[address])

                reasons = {
                    "download": (OSError, "download failed"),
                    "checksum": (ValueError, "SHA-256 mismatch"),
                    "missing": (ValueError, "missing build assets"),
                    "unsafe": (ValueError, "Invalid checksum record"),
                    "version": (ValueError, "metadata disagree"),
                    "prerelease": (ValueError, "non-final release"),
                    "install": (ValueError, "Missing checksummed install script"),
                }
                with (
                    patch("urllib.request.urlopen", new=download),
                    patch("subprocess.run", new=self.host),
                    self.assertRaisesRegex(*reasons[failure]),
                ):
                    operation.resolve("clavis-shell")
                self.assertEqual(self.host.clones, [])
                self.assertEqual(self.host.built, [])
                self.assertEqual(self.host.transactions, [])

    def test_release_below_minimum_is_rejected_before_build(self):
        with self.assertRaisesRegex(ValueError, "does not satisfy"):
            self.resolve_release("clavis-shell>=2026.9.13")
        self.assertEqual(self.host.built, [])
        self.assertEqual(self.host.transactions, [])

    def test_release_at_minimum_is_installable(self):
        self.resolve_release("clavis-shell>=2026.9.12-1")
        self.assertEqual(self.host.transactions, ["clavis-shell"])

    def test_release_above_minimum_is_installable(self):
        self.resolve_release("clavis-shell>=2026.9.11")
        self.assertEqual(self.host.transactions, ["clavis-shell"])

    def test_clavis_release_is_pinned_and_third_party_still_uses_aur(self):
        data = {**DATA, "installerRelease": "v2026.9.12"}
        data["packages"] = {"clavis-shell": {"runtime": [], "optional": [
            {"package": "example-tool", "aur": "example-tools", "defaultInstall": False}
        ]}}
        operation = installer.Installer(args(), data)
        operation.work = self.root
        responses, _ = self.release_fixture("clavis-shell")
        repository = DATA["releaseSources"]["clavis-shell"]["repository"]
        del responses[f"https://api.github.com/repos/{repository}/releases/latest"]
        with patch("urllib.request.urlopen", new=lambda url, **kw: io.BytesIO(responses[url])):
            base, path = operation.checkout("clavis-shell")
        self.assertEqual(base, "clavis-shell")
        self.assertEqual((path / "clavis-shell-2026.9.12.tar.gz").read_bytes(), b"release source")
        aur_path = self.root / "example-tools"
        with patch("subprocess.run", new=self.host):
            self.assertEqual(operation.checkout("example-tool"), ("example-tools", aur_path))
        self.assertEqual(self.host.clones, ["https://aur.archlinux.org/example-tools.git"])

    def test_generated_installer_embeds_its_release_version(self):
        target = self.root / "install-arch.sh"
        subprocess.run(
            [
                str(ROOT / "scripts/ci/release.sh"),
                "installer",
                "--output",
                str(target),
            ],
            check=True,
        )
        result = subprocess.run(
            [
                "bash",
                str(target),
                "--dry-run",
                "--non-interactive",
                *["--" + choice.replace("_", "-") + "=no" for choice in installer.CHOICES],
            ],
            capture_output=True,
            text=True,
            check=True,
        )
        self.assertIn("Clavis v" + (ROOT / "VERSION").read_text().strip(), result.stdout)
        packages = next(line.split()[1:] for line in result.stdout.splitlines() if line.startswith("Packages: "))
        self.assertIn("clavis-shell", packages)
        self.assertEqual(packages.count("ttf-material-symbols-variable"), 1)
        for retired in ("paru", "rclone", "slurp"):
            with self.subTest(package=retired):
                self.assertNotIn(retired, packages)

    def test_active_services_are_not_restarted(self):
        operation = installer.Installer(args(enable_shell="yes", start_now="yes"), DATA)
        operation.select_choices()
        self.host.active = {"niri.service", "clavis-shell.service", "clavis-clipboard.service"}
        with patch("subprocess.run", new=self.host):
            operation.services(True)
        self.assertEqual(self.host.activations, [])
        self.assertEqual(self.host.enabled, {"clavis-shell.service"})

    def test_conflicts_and_denials_leave_services_untouched(self):
        for safe, choice in [(False, "yes"), (True, "no")]:
            with self.subTest(safe=safe, choice=choice), patch("subprocess.run", new=self.host):
                operation = installer.Installer(args(enable_shell=choice, start_now=choice), DATA)
                operation.select_choices()
                operation.services(safe)
                self.assertEqual(self.host.reloads, 0)
                self.assertEqual(self.host.enabled, set())
                self.assertEqual(self.host.activations, [])

    def test_immediate_start_requires_niri_but_not_autostart(self):
        operation = installer.Installer(args(start_now="yes"), DATA)
        operation.select_choices()
        with patch("subprocess.run", new=self.host):
            operation.services(True)
            self.assertEqual(self.host.activations, [])
            self.host.active.add("niri.service")
            operation.services(True)
            operation.services(True)
        self.assertCountEqual(self.host.activations, ["clavis-shell.service", "clavis-clipboard.service"])
        self.assertEqual(self.host.enabled, set())

    def test_diagnostics_preserve_overrides_and_report_invalid_protocols(self):
        existing = self.root / "config/quickshell/clavis/shell.qml"
        existing.parent.mkdir(parents=True)
        existing.write_text("user configuration")
        operation = installer.Installer(args(), DATA)

        with (
            patch("subprocess.run", new=self.host),
            patch("sys.stdout", new_callable=io.StringIO) as output,
        ):
            self.assertFalse(operation.diagnostics())
        self.assertEqual(existing.read_text(), "user configuration")
        self.assertTrue(any("overrides preserved" in error for error in operation.conflicts))
        self.assertTrue(any("clavis-ctl doctor" in error for error in operation.conflicts))
        self.assertTrue(any("clavis-sysmon metrics" in error for error in operation.conflicts))
        self.assertIn("DDC access: unavailable", output.getvalue())
        self.assertIn("Desktop GSettings schema: missing", output.getvalue())

    def test_dry_run_and_no_terminal_do_not_mutate(self):
        commands = self.root / "bin"
        commands.mkdir()
        log = self.root / "sudo-called"
        sudo = commands / "sudo"
        sudo.write_text(f"#!/bin/sh\ntouch '{log}'\nexit 91\n")
        sudo.chmod(0o755)
        environment = {**self.environment, "PATH": str(commands) + ":" + os.environ["PATH"]}
        flags = ["--" + key.replace("_", "-") + "=no" for key in installer.CHOICES]
        result = subprocess.run(
            [
                sys.executable,
                str(ROOT / "scripts/install/arch.py"),
                "--dry-run",
                "--non-interactive",
                *flags,
            ],
            capture_output=True,
            text=True,
            env=environment,
            start_new_session=True,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Dry run", result.stdout)
        result = subprocess.run(
            [sys.executable, str(ROOT / "scripts/install/arch.py")],
            capture_output=True,
            text=True,
            env=environment,
            start_new_session=True,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("No terminal", result.stderr)
        self.assertFalse(log.exists())
        self.assertFalse((self.root / "state").exists())

    def test_pipe_input_uses_controlling_terminal(self):
        import fcntl
        import pty
        import select
        import termios
        import time

        commands = self.root / "bin"
        commands.mkdir()
        for name, body in (
            ("pacman", "exit 1"),
            ("sudo", 'read -r response; printf "transaction-answer:%s\\n" "$response"; exit 91'),
        ):
            target = commands / name
            target.write_text("#!/bin/sh\n" + body + "\n")
            target.chmod(0o755)
        master, slave = pty.openpty()

        def controlling_terminal():
            os.setsid()
            fcntl.ioctl(slave, termios.TIOCSCTTY, 0)

        environment = {**self.environment, "PATH": str(commands) + ":" + os.environ["PATH"]}
        process = subprocess.Popen(
            [sys.executable, str(ROOT / "scripts/install/arch.py")],
            stdin=subprocess.PIPE,
            stdout=slave,
            stderr=slave,
            env=environment,
            preexec_fn=controlling_terminal,
        )
        os.close(slave)
        process.stdin.close()  # Just like the exhausted stdin of curl | bash.
        os.write(master, b"y\n\nn\nn\nn\n")
        output = b""
        answered_transaction = False
        deadline = time.monotonic() + 15
        try:
            while time.monotonic() < deadline:
                if select.select([master], [], [], 0.2)[0]:
                    try:
                        chunk = os.read(master, 65536)
                    except OSError:
                        break
                    if not chunk:
                        break
                    output += chunk
                    if b"start_now: False" in output and not answered_transaction:
                        # The Python prompt reader must not consume pacman's later answer.
                        os.write(master, b"n\n")
                        answered_transaction = True
                elif process.poll() is not None:
                    break
            if process.poll() is None:
                process.kill()
            process.wait(timeout=5)
        finally:
            os.close(master)
        self.assertIn(b"keyboard_access: True", output)
        self.assertIn(b"power_access: False", output)
        self.assertIn(b"Arch dependency preparation", output)
        self.assertIn(b"transaction-answer:n", output)
        self.assertFalse((self.root / "state").exists())

    def test_bootstrap_checks_integrity_and_download_errors(self):
        commands = self.root / "bin"
        commands.mkdir()
        payload = b"#!/bin/bash\nprintf 'verified installer executed\\n'\n"
        (self.root / "install-arch.sh").write_bytes(payload)
        (self.root / "SHA256SUMS").write_text(
            hashlib.sha256(payload).hexdigest() + "  install-arch.sh\n"
        )
        curl = commands / "curl"
        curl.write_text("""#!/usr/bin/env python3
import json,os,sys
from pathlib import Path
root=Path(os.environ['BOOTSTRAP_FIXTURE'])
url=next(x for x in sys.argv if x.startswith('https://'))
api_url='https://api.github.com/repos/wxmyyds/quickshell/releases/latest'
release_prefix='https://github.com/wxmyyds/quickshell/releases/download/v2026.9.12/'
if os.environ.get('DOWNLOAD_FAIL')=='1':
    sys.exit(22)
if url==api_url:
    print(json.dumps({'tag_name':'v2026.9.12'}))
elif url.startswith(release_prefix):
    output=Path(sys.argv[sys.argv.index('--output')+1])
    output.write_bytes((root/url.rsplit('/',1)[1]).read_bytes())
else:
    sys.exit(22)
""")
        curl.chmod(0o755)
        environment = {
            **self.environment,
            "PATH": str(commands) + ":" + os.environ["PATH"],
            "BOOTSTRAP_FIXTURE": str(self.root),
        }
        result = subprocess.run(
            ["bash", str(ROOT / "install.sh")], capture_output=True, text=True, env=environment
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("verified installer executed", result.stdout)
        (self.root / "install-arch.sh").write_bytes(b"corrupt")
        result = subprocess.run(
            ["bash", str(ROOT / "install.sh")], capture_output=True, text=True, env=environment
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("checksum mismatch", result.stderr)
        result = subprocess.run(
            ["bash", str(ROOT / "install.sh")],
            capture_output=True,
            text=True,
            env={**environment, "DOWNLOAD_FAIL": "1"},
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("executed", result.stdout)


if __name__ == "__main__":
    unittest.main()
