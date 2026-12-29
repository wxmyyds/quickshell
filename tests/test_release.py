"""Date versions and shipped source/metadata are public release contracts."""

import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import tarfile
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


class ReleaseContracts(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name) / "repository"
        self.tool = self.root / "scripts/ci/release.sh"
        self.tool.parent.mkdir(parents=True)
        shutil.copy2(ROOT / "scripts/ci/release.sh", self.tool)
        (self.root / "packaging").mkdir()
        self.manifest = self.root / "packaging/dependencies.json"
        shutil.copyfile(ROOT / "packaging/dependencies.json", self.manifest)

    def cli(self, *args, error=None):
        result = subprocess.run([self.tool, *args], cwd=self.root, capture_output=True, text=True)
        if error is None:
            self.assertEqual(result.returncode, 0, result.stderr)
        else:
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(error, result.stderr)
        return result.stdout.strip()

    def verify(self, directory, commit, error=None):
        self.cli("verify-assets", directory, "--tag", "v2026.9.12", "--commit", commit, error=error)

    def test_spectrum_build_uses_system_fftw_without_external_cava(self):
        for options in ((), ("--ci",)):
            with self.subTest(options=options):
                rows = self.cli("dependencies", *options).splitlines()
                packages = {name: source for source, name in (row.split("\t") for row in rows)}
                self.assertFalse({"cava", "libcava"}.intersection(packages))
                self.assertEqual(packages["fftw"], "-")

    def test_ci_dependency_requests(self):
        rows = self.cli("dependencies", "--ci").splitlines()
        self.assertIn("-\tttf-material-symbols-variable", rows)
        packages = {re.split(r"[<>=]", row.split("\t")[1], maxsplit=1)[0] for row in rows}
        self.assertFalse({"which", "imagemagick", "grim"}.intersection(packages))

    def test_arch_package_dependency_roles(self):
        shutil.copytree(ROOT / "packaging/arch", self.root / "packaging/arch")
        prefix = "clavis-shell-" + (ROOT / "VERSION").read_text().strip()
        source = self.root / f"{prefix}.tar.gz"
        with tarfile.open(source, "w:gz") as archive:
            archive.add(ROOT / "VERSION", arcname=f"{prefix}/VERSION")
        self.cli("render", "--output", self.root, "--archive", source)
        dependencies = {}
        for line in (self.root / ".SRCINFO").read_text().splitlines():
            key, _, value = line.strip().partition(" = ")
            if key in {"makedepends", "checkdepends", "depends", "optdepends"}:
                package = re.split(r"[<>=:]", value, maxsplit=1)[0]
                dependencies.setdefault(package, set()).add(key)
        with self.subTest(package="ttf-material-symbols-variable"):
            self.assertEqual(dependencies.get("ttf-material-symbols-variable"), {"depends"})
        for package in ("paru", "which", "imagemagick", "grim", "rclone", "slurp"):
            with self.subTest(package=package):
                self.assertNotIn(package, dependencies)

    def test_date_versions_and_same_day_retries(self):
        def git(*args):
            subprocess.run(["git", "-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
                            *args], cwd=self.root, check=True)

        git("init", "-q")
        git("commit", "--allow-empty", "-qm", "fixture")
        self.assertEqual(self.cli("next-version", "--date", "2026-09-12"), "2026.9.12")
        for tag in ("v0.1.0", "v2026.9.12", "v2026.9.12.1", "unrelated"):
            git("tag", tag)
        self.assertEqual(self.cli("next-version", "--date", "2026-09-12"), "2026.9.12.2")
        self.assertEqual(self.cli("next-version", "--date", "2026-10-01"), "2026.10.1")
        git("tag", "v2026.12.31")
        self.assertEqual(self.cli("next-version", "--date", "2027-01-01"), "2027.1.1")
        self.cli("next-version", "--date", "2026-09-12", error="future release")
        for invalid in ("0.1.0", "2026.09.12", "2026.2.30", "2026.9.12.0", "2026.9.12.65536"):
            self.cli("stamp", invalid, error="Invalid date version")

    @unittest.skipUnless(shutil.which("vercmp"), "pacman version comparator unavailable")
    def test_arch_version_order(self):
        versions = ["0.2.0", "2026.9.12", "2026.9.12.1", "2026.9.13", "2026.10.1", "2027.1.1"]
        for first, second in zip(versions, versions[1:]):
            result = subprocess.check_output(["vercmp", first, second], text=True)
            self.assertLess(int(result), 0)

    def test_source_archive_is_reproducible_and_excludes_private_data(self):
        with tempfile.TemporaryDirectory() as directory:
            root = self.root
            config = {
                "name": "example",
                "versionFile": "VERSION",
                "sourceRoots": ["VERSION", "public"],
                "build": [],
                "check": [],
                "ci": [],
                "packages": {},
            }
            (root / "packaging/dependencies.json").write_text(json.dumps(config))
            (root / "VERSION").write_text("2026.9.12\n")
            (root / "public").mkdir()
            (root / "public/example.txt").write_text("release content\n")
            (root / ".env").write_text("PRIVATE=not-for-release\n")
            subprocess.run(["git", "init", "-q", str(root)], check=True)
            subprocess.run(["git", "-C", str(root), "add", "."], check=True)
            subprocess.run(
                [
                    "git",
                    "-C",
                    str(root),
                    "-c",
                    "user.name=Fixture",
                    "-c",
                    "user.email=fixture@example.invalid",
                    "commit",
                    "-qm",
                    "fixture",
                ],
                check=True,
            )
            (root / "public/uncommitted.txt").write_text("not committed")
            first = Path(self.cli("source", "--output", Path(directory) / "first"))
            second = Path(self.cli("source", "--output", Path(directory) / "second"))
            self.assertEqual(first.read_bytes(), second.read_bytes())
            with tarfile.open(first) as archive:
                names = set(archive.getnames())
                self.assertIn("example-2026.9.12/public/example.txt", names)
                self.assertNotIn("example-2026.9.12/.env", names)
                self.assertNotIn("example-2026.9.12/public/uncommitted.txt", names)
                metadata = json.load(archive.extractfile("example-2026.9.12/RELEASE.json"))
                self.assertEqual(metadata["version"], "2026.9.12")
                self.assertFalse(metadata["workingTree"])
                self.assertTrue(all(m.uid == 0 and m.gid == 0 for m in archive.getmembers()))
            (first.parent / "PKGBUILD").write_text("package fixture")
            (first.parent / ".SRCINFO").write_text(
                "pkgbase = example\npkgver = 2026.9.12\npkgrel = 1\n"
                + f"sha256sums = {sha256(first)}\n"
            )
            self.cli("checksums", first.parent)
            self.verify(first.parent, metadata["commit"])
            if shutil.which("makepkg"):
                templates = root / "packaging/arch"
                templates.mkdir()
                (templates / "PKGBUILD.in").write_text(
                    "pkgname=example\npkgver=@PKGVER@\npkgrel=@PKGREL@\narch=(any)\n"
                    "source=(example-$pkgver.tar.gz)\nsha256sums=('@SHA256@')\n"
                    "package() { :; }\n"
                )
                (root / "VERSION").write_text("2026.10.1\n")
                self.cli("render", "--output", first.parent, "--archive", first, "--pkgrel", "2")
                fields = dict(
                    line.strip().split(" = ", 1)
                    for line in (first.parent / ".SRCINFO").read_text().splitlines()
                    if " = " in line
                )
                self.assertEqual(fields["pkgver"], "2026.9.12")
                self.assertEqual(fields["pkgrel"], "2")
                self.cli("checksums", first.parent)
                self.verify(first.parent, metadata["commit"])
            self.verify(first.parent, "wrong-commit", "tested tag commit")
            (first.parent / "PKGBUILD").write_text("corrupted")
            self.verify(first.parent, metadata["commit"], "checksum mismatch")

    def test_clavis_release_requires_the_matching_binary_package(self):
        import io

        with tempfile.TemporaryDirectory() as directory:
            root = self.root
            config = {
                "name": "clavis-shell",
                "arch": "x86_64",
                "versionFile": "VERSION",
                "build": [],
                "check": [],
                "ci": [],
                "packages": {"clavis-shell": {"runtime": [], "optional": []}},
            }
            (root / "packaging/dependencies.json").write_text(json.dumps(config))
            assets = Path(directory) / "assets"
            assets.mkdir()
            source = assets / "clavis-shell-2026.9.12.tar.gz"
            with tarfile.open(source, "w:gz") as archive:
                payloads = {
                    "VERSION": b"2026.9.12\n",
                    "RELEASE.json": json.dumps(
                        {"version": "2026.9.12", "commit": "fixture", "workingTree": False}
                    ).encode(),
                }
                for name, payload in payloads.items():
                    entry = tarfile.TarInfo("clavis-shell-2026.9.12/" + name)
                    entry.size = len(payload)
                    archive.addfile(entry, io.BytesIO(payload))
            (assets / "PKGBUILD").write_text("fixture")
            (assets / "install-arch.sh").write_text("fixture")
            (assets / "clavis-shell.install").write_text("fixture")
            (assets / ".SRCINFO").write_text(
                "pkgbase = clavis-shell\npkgver = 2026.9.12\npkgrel = 1\n"
                "pkgname = clavis-shell\ninstall = clavis-shell.install\n"
                + f"sha256sums = {sha256(source)}\n"
            )
            self.cli("checksums", assets)
            self.verify(assets, "fixture", "binary package")
            binary = assets / "clavis-shell-2026.9.12-1-x86_64.pkg.tar.zst"
            binary.write_bytes(b"already validated by the Arch build job")
            extra = assets / "clavis-extra-2026.9.12-1-x86_64.pkg.tar.zst"
            extra.write_bytes(b"unexpected package")
            self.cli("checksums", assets)
            self.verify(assets, "fixture", "binary package")
            extra.unlink()
            self.cli("checksums", assets)
            self.verify(assets, "fixture")
            wrong = binary.with_name("clavis-shell-2026.9.12-2-x86_64.pkg.tar.zst")
            binary.rename(wrong)
            self.cli("checksums", assets)
            self.verify(assets, "fixture", "binary package")
            wrong.rename(binary)
            self.cli("checksums", assets)
            binary.write_bytes(b"tampered")
            self.verify(assets, "fixture", "checksum mismatch")

    def test_resource_checksum_failure_does_not_publish_cache(self):
        resource = self.root / "corrupt.tgz"
        resource.write_bytes(b"corrupt")
        config = json.loads(self.manifest.read_text())
        config["resources"] = [dict(config["resources"][0], url=resource.as_uri(), name="fixture", sha256="0" * 64)]
        self.manifest.write_text(json.dumps(config))
        cache = self.root / "cache"
        self.cli("bundle-resources", "--cache", cache, error="Resource checksum mismatch: fixture")
        self.assertEqual(list(cache.iterdir()), [])


if __name__ == "__main__":
    unittest.main()
