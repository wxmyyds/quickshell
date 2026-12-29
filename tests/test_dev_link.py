"""Public CLI contracts for the development link; never touch the real session."""

import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "scripts/dev/link.py"


class DevLinkTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="clavis dev ")
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.env = dict(os.environ, HOME=tmp.name, XDG_CONFIG_HOME="")
        self.parent = self.home / ".config/quickshell"
        self.link = self.parent / "clavis"

    def invoke(self, action, *, success=True):
        result = subprocess.run([SCRIPT, action], cwd=self.home, env=self.env,
                                text=True, capture_output=True)
        if success:
            self.assertEqual(result.returncode, 0, result.stderr)
        else:
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(str(self.link), result.stderr)

    def test_repeatable_round_trip_leaves_no_files_or_directories(self):
        self.invoke("remove")
        self.assertEqual(list(self.home.iterdir()), [])
        for _ in range(2):
            self.invoke("create")
            self.assertTrue(self.link.is_symlink())
            self.assertEqual(self.link.resolve(strict=True), ROOT)
        for _ in range(2):
            self.invoke("remove")
            self.assertEqual(list(self.home.iterdir()), [])

    def test_custom_xdg_home_preserves_an_existing_empty_directory(self):
        config = self.home / "custom config"
        config.mkdir()
        self.env["XDG_CONFIG_HOME"] = str(config)
        self.invoke("create")
        self.assertEqual((config / "quickshell/clavis").resolve(strict=True), ROOT)
        self.invoke("remove")
        self.assertEqual(list(config.iterdir()), [])
        self.assertEqual(list(self.home.iterdir()), [config])

    def test_existing_relative_link_to_this_checkout_is_recognized(self):
        self.parent.mkdir(parents=True)
        self.link.symlink_to(os.path.relpath(ROOT, self.parent))
        self.invoke("create")
        self.invoke("remove")
        self.assertEqual(list(self.parent.iterdir()), [])

    def test_new_sibling_config_survives_cleanup(self):
        self.invoke("create")
        other = self.parent / "other"
        other.write_text("keep")
        self.invoke("remove")
        self.assertEqual(list(self.parent.iterdir()), [other])
        self.assertEqual(other.read_text(), "keep")
        self.assertEqual(list(self.parent.parent.iterdir()), [self.parent])

    def assert_protected(self):
        for action in ("create", "remove"):
            self.invoke(action, success=False)
            self.assertEqual(list(self.parent.iterdir()), [self.link])

    def test_real_file_is_protected(self):
        self.parent.mkdir(parents=True)
        self.link.write_text("keep")
        self.assert_protected()
        self.assertEqual(self.link.read_text(), "keep")

    def test_real_directory_is_protected(self):
        self.link.mkdir(parents=True)
        self.assert_protected()
        self.assertEqual(list(self.link.iterdir()), [])

    def test_foreign_link_is_protected(self):
        self.parent.mkdir(parents=True)
        other = self.home / "another checkout"
        other.mkdir()
        self.link.symlink_to(other)
        self.assert_protected()
        self.assertEqual(self.link.readlink(), other)

    def test_dangling_link_is_protected(self):
        self.parent.mkdir(parents=True)
        self.link.symlink_to("missing")
        self.assert_protected()
        self.assertEqual(self.link.readlink(), Path("missing"))

    def test_removal_can_finish_after_the_link_was_removed_by_hand(self):
        self.invoke("create")
        self.link.unlink()
        self.invoke("remove")
        self.assertEqual(list(self.home.iterdir()), [])

    def test_cleanup_can_be_retried_after_parent_write_access_returns(self):
        config = self.parent.parent
        config.mkdir()
        self.invoke("create")
        config.chmod(0o500)
        try:
            self.invoke("remove", success=False)
        finally:
            config.chmod(0o700)
        self.invoke("remove")
        self.assertEqual(list(config.iterdir()), [])

    def test_permission_failure_is_reported_without_claiming_success(self):
        self.parent.mkdir(parents=True, mode=0o500)
        self.addCleanup(self.parent.chmod, 0o700)
        self.invoke("create", success=False)
        self.assertEqual(list(self.parent.iterdir()), [])


if __name__ == "__main__":
    unittest.main()
