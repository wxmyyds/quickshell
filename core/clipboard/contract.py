"""Black-box protocol tests. No host tools, user data or Wayland connection."""

import json
from pathlib import Path
import socketserver
import subprocess
import sys
import tempfile
import threading
import unittest
from urllib.parse import unquote, urlsplit


EXE = str(Path(sys.argv.pop(1)).resolve())
PNG = b"\x89PNG\r\n\x1a\n" + bytes(8) + bytes.fromhex("0000001000000008")
TEXT = "text/plain;charset=utf-8"

# Finite stand-ins implement only the external tools' command-line contracts.
DOUBLE = r'''
import json, os, subprocess, sys
from pathlib import Path

name = Path(sys.argv[0]).name
args = sys.argv[1:]
root = Path(os.environ["HOME"])
record = root / "record"
if name == "cliphist":
    if args == ["list"]:
        sys.stdout.buffer.write((root / "rows").read_bytes())
    elif args == ["decode"]:
        ident = sys.stdin.buffer.read().decode()
        if ident == "9":
            sys.stdout.buffer.write(b"private" * 1024 * 1024)
            print("private", file=sys.stderr)
            sys.exit(1)
        sys.stdout.buffer.write((root / ident).read_bytes())
    elif args == ["delete"]:
        (root / sys.stdin.buffer.read().decode()).unlink()
    elif args == ["wipe"]:
        (root / "rows").write_bytes(b"")
    elif len(args) == 3 and args[0] == "-max-items" and args[2] == "store":
        with record.open("a") as f:
            print(args[1], file=f)
        (root / "1").write_bytes(sys.stdin.buffer.read())
    else:
        sys.exit(4)
elif name == "wl-copy":
    if args[:2] != ["--foreground", "--type"] or len(args) != 3:
        sys.exit(4)
    (root / "mime").write_text(args[2])
    (root / "copied").write_bytes(sys.stdin.buffer.read())
    sys.exit(int(os.environ.get("COPY_EXIT", 0)))
elif name == "wl-paste":
    if args[0] == "--watch":
        callback = args[1:]
        if os.environ.get("CHECK_WATCH"):
            for command in ("status", "watch"):
                result = subprocess.run([callback[0], command, "--json"], capture_output=True, timeout=3,
                                        env=dict(os.environ, CHECK_WATCH=""))
                (root / command).write_bytes(result.stdout)
        for i, data in enumerate((root / "events").read_bytes().split(b"|")):
            if i:
                subprocess.run([callback[0], "config", "--max-items", "50"], check=True)
            result = subprocess.run(callback, input=data, timeout=5)
            if result.returncode:
                sys.exit(result.returncode)
    elif args == ["--list-types"]:
        (root / "queried").touch()
        sys.stdout.buffer.write((root / "offers").read_bytes())
    elif args[:2] == ["--no-newline", "--type"]:
        (root / "selected").write_text(args[2])
        sys.stdout.buffer.write((root / "preferred").read_bytes())
    else:
        sys.exit(4)
'''


class Clipboard(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = root = Path(tmp.name)
        tools = root / "bin"
        tools.mkdir()
        for name in ("cliphist", "wl-paste", "wl-copy"):
            path = tools / name
            path.write_text(f"#!{sys.executable} -I\n" + DOUBLE)
            path.chmod(0o700)
        self.env = dict(
            HOME=str(root), PATH=str(tools), XDG_RUNTIME_DIR=str(root),
            XDG_CONFIG_HOME=str(root / "config"), XDG_CACHE_HOME=str(root / "cache"),
            XDG_DATA_HOME=str(root / "data"), LANG="C.UTF-8",
        )
        self.config = root / "config/key/clipboard.json"
        self.record = root / "record"

    def invoke(self, *args, data=b"", code=0, **env):
        result = subprocess.run(
            [EXE, *args], env=dict(self.env, **env), cwd=self.root, input=data,
            capture_output=True, timeout=12,
        )
        self.assertEqual(result.returncode, code, (result.stdout[:512], result.stderr[:512]))
        return result

    def request(self, *args, code=0, error=None, **options):
        result = self.invoke(*args, "--format", "json", code=code, **options)
        response = json.loads(result.stdout)
        self.assertEqual(response["schemaVersion"], 1)
        self.assertEqual(response["command"], "clipboard." + args[0])
        self.assertIs(response["ok"], code == 0)
        if error:
            self.assertEqual(response["error"]["code"], error)
            self.assertTrue(response["error"]["message"])
        else:
            self.assertIsNone(response["error"])
        return response

    def pick_color(self, reply, **options):
        class Niri(socketserver.StreamRequestHandler):
            def handle(self):
                self.connection.settimeout(2)
                request = json.loads(self.rfile.readline())
                result = reply if request == "PickColor" else {"Err": "unsupported request"}
                self.wfile.write(json.dumps(result).encode() + b"\n")

        path = str(self.root / "niri.sock")
        with socketserver.UnixStreamServer(path, Niri) as server:
            worker = threading.Thread(target=server.serve_forever, args=(0.02,))
            worker.start()
            try:
                return self.request("pick-color", NIRI_SOCKET=path, **options)
            finally:
                server.shutdown()
                worker.join()
                Path(path).unlink()

    def test_pick_color_copies_hex_without_history_or_a_watcher(self):
        (self.root / "bin/cliphist").unlink()
        for rgb, expected in [([0, 0.5, 1], b"#0080FF"), ([1, 0, 0.25], b"#FF0040")]:
            response = self.pick_color({"Ok": {"PickedColor": {"rgb": rgb}}})
            self.assertIs(response["copied"], True)
            self.assertEqual((self.root / "copied").read_bytes(), expected)
            self.assertEqual((self.root / "mime").read_text(), TEXT)

    def test_cancel_and_invalid_colors_preserve_clipboard(self):
        clipboard = self.root / "copied"
        clipboard.write_bytes(b"keep")
        response = self.pick_color({"Ok": {"PickedColor": None}})
        self.assertIs(response["copied"], False)
        self.assertEqual(clipboard.read_bytes(), b"keep")
        for rgb in ([0, 0], [1, 0, 0, 0], [0, -0.1, 1], [1.01, 0, 1], ["0", 1, 0], [True, 0, 0]):
            with self.subTest(rgb=rgb):
                self.pick_color({"Ok": {"PickedColor": {"rgb": rgb}}}, code=1, error="invalid_picked_color")
                self.assertEqual(clipboard.read_bytes(), b"keep")
        self.pick_color({"Ok": {"PickedWindow": None}}, code=1, error="invalid_picked_color")
        error = self.pick_color({"Err": "permission denied"}, code=1, error="color_pick_failed")
        self.assertIn("permission denied", error["error"]["message"])
        self.assertEqual(clipboard.read_bytes(), b"keep")

    def test_pick_color_reports_unavailable_services(self):
        self.request("pick-color", code=1, error="color_pick_failed")
        self.assertFalse((self.root / "copied").exists())
        self.pick_color({"Ok": {"PickedColor": {"rgb": [0, 0, 0]}}}, COPY_EXIT="7", code=1,
                        error="wl_copy_failed")
        (self.root / "bin/wl-copy").unlink()
        self.request("pick-color", code=3, error="wl_copy_unavailable")

    def test_limit_roundtrip_and_corruption(self):
        self.assertEqual(self.request("config", PATH=str(self.root))["maxItems"], 500)
        self.assertFalse(self.config.exists())
        self.request("config", "--max-items", "750")
        self.assertEqual(json.loads(self.invoke("config", "--json").stdout)["maxItems"], 750)
        self.assertEqual(self.config.stat().st_mode & 0o777, 0o600)
        self.config.write_text('{"nested":{"maxItems":500},"maxItems":750,"opaque":18446744073709551615}')
        self.request("config", "--max-items", "50")
        saved = json.loads(self.config.read_text())
        self.assertEqual(saved, dict(nested=dict(maxItems=500), maxItems=50, opaque=2**64 - 1))
        for value in ("0", "75", "500.0", "800", "-50"):
            self.request("config", "--max-items", value, code=2, error="invalid_clipboard_limit")
            self.assertEqual(json.loads(self.config.read_text()), saved)
        (self.root / "offers").write_text("text/plain")
        for bad in (b"{", b"{}", b'{"maxItems":true}', b'{"maxItems":500.0}', b'{"maxItems":75}'):
            self.config.write_bytes(bad)
            self.request("config", "--max-items", "50", code=1, error="clipboard_config_read_failed")
            self.request("store", "--stdin", data=b"keep", CLIPBOARD_TYPE="text/plain", code=1,
                         error="clipboard_config_read_failed")
            self.assertEqual(self.config.read_bytes(), bad)
            self.assertFalse(self.record.exists())

    def test_watch_lifetime_and_live_retention(self):
        self.request("status", code=3, error="cliphist_watcher_inactive")
        self.request("watch", XDG_RUNTIME_DIR="", code=1, error="runtime_directory_unavailable")
        self.request("config", "--max-items", "750")
        (self.root / "events").write_bytes(b"first|second")
        (self.root / "offers").write_text("text/plain\ntext/html")
        self.invoke("watch", CHECK_WATCH="yes", CLIPBOARD_TYPE="text/plain")
        self.assertTrue(json.loads((self.root / "status").read_text())["watcherRunning"])
        self.assertEqual(json.loads((self.root / "watch").read_text())["error"]["code"],
                         "clipboard_watcher_already_running")
        self.request("status", code=3, error="cliphist_watcher_inactive")
        self.assertEqual(self.record.read_text().splitlines(), ["750", "50"])
        self.assertEqual((self.root / "1").read_bytes(), b"second")
        self.assertFalse((self.root / "selected").exists())

    def test_privacy_and_changed_offers(self):
        for state, data in (("sensitive", b"secret"), ("clear", b"discard"), ("nil", b"discard"), ("data", b"")):
            response = self.request("store", "--stdin", data=data, CLIPBOARD_STATE=state)
            self.assertFalse(response["stored"])
        self.assertFalse((self.root / "queried").exists())
        offers = self.root / "offers"
        offers.write_text("text/plain\nx-kde-passwordManagerHint\n")
        self.assertTrue(self.request("store", "--stdin", data=b"secret", CLIPBOARD_TYPE="text/plain")["skippedSensitive"])
        offers.write_text("application/octet-stream")
        self.request("store", code=1, error="clipboard_mime_unsupported")
        self.assertFalse(self.record.exists())
        offers.unlink()
        for types in (None, "image/png", "text/plain\nimage/png"):
            if types:
                offers.write_text(types)
            self.request("store", "--stdin", data=b"captured", CLIPBOARD_TYPE="text/plain")
            self.assertEqual((self.root / "1").read_bytes(), b"captured")
        self.request("store", code=1, error="clipboard_read_failed")

    def test_bounded_input_and_private_failures(self):
        self.request("store", "--stdin", data=b"x" * (64 * 1024 * 1024 + 1), CLIPBOARD_TYPE=TEXT,
                     code=1, error="clipboard_payload_too_large")
        self.assertFalse((self.root / "queried").exists())
        self.assertFalse(self.record.exists())
        with (self.root / "1").open("wb") as stream:
            stream.truncate(64 * 1024 * 1024 + 1)
        self.request("restore", "1", code=1, error="clipboard_payload_too_large")
        self.assertFalse((self.root / "copied").exists())
        result = self.invoke("inspect", "9", "--json", code=1)
        self.assertNotIn(b"private", result.stdout + result.stderr)

    def test_large_callback_preserves_every_byte(self):
        (self.root / "offers").write_text("text/plain")
        data = b"line\r\n" * 100000
        self.request("store", "--stdin", data=data, CLIPBOARD_TYPE="text/plain")
        self.assertEqual((self.root / "1").read_bytes(), data)

    def test_preferred_representation(self):
        for offered, expected in (
            ("text/plain\nimage/png\ntext/uri-list\nx-special/gnome-copied-files", "x-special/gnome-copied-files"),
            ("text/html\ntext/plain\nimage/png", "image/png"),
            ('text/plain\nText/Plain; charset="UTF-8"', 'Text/Plain; charset="UTF-8"'),
            ("text/html\ntext/markdown", "text/markdown"),
            ("application/json\ntext/x-notes", "text/x-notes"),
            ("application/xml\napplication/json", "application/json"),
        ):
            (self.root / "offers").write_text(offered)
            (self.root / "preferred").write_bytes(b"no final newline")
            self.assertEqual(self.request("store")["selectedMime"], expected)
            self.assertEqual((self.root / "selected").read_text(), expected)
            self.assertEqual((self.root / "1").read_bytes(), b"no final newline")
        (self.root / "offers").write_text("image/png\ntext/plain")
        (self.root / "preferred").write_bytes(PNG)
        (self.root / "events").write_bytes(b"alternate")
        self.invoke("watch", CLIPBOARD_TYPE="text/plain")
        self.assertEqual((self.root / "1").read_bytes(), PNG)

    def test_listing_and_dependency_errors(self):
        rows = self.root / "rows"
        rows.write_text("bad\n0\tinvalid\n800\t[[ binary data 12 KB jpg 8x9 ]]\n" +
                        "".join(f"{i}\tentry {i}\n" for i in range(799, 0, -1)))
        response = self.request("list", "--limit", "800")
        self.assertEqual(response["capabilities"], dict(inspect=True, preview=True, mimeRestore=True,
            mimeAwareStore=True, singleRepresentation=True, multiMime=False, originalMimePreserved=False))
        entries = response["entries"]
        self.assertEqual(len(entries), 750)
        self.assertEqual(entries[0]["mimeType"], "image/jpeg")
        self.assertEqual(entries[-1]["id"], "51")
        self.assertNotIn("characterCount", entries[-1])
        self.request("delete", "0", code=2, error="usage_error")
        self.request("inspect", "12", code=1, error="clipboard_inspect_failed")
        self.request("restore", "12", code=1, error="cliphist_decode_failed")
        (self.root / "bin/wl-copy").unlink()
        self.assertFalse(self.request("list")["canRestore"])
        self.request("restore", "1", code=3, error="wl_copy_unavailable")
        self.request("list", PATH=str(self.root), code=3, error="cliphist_unavailable")
        self.request("store", PATH=str(self.root), code=3, error="clipboard_dependency_unavailable")
        rows.write_bytes(b"")
        self.request("list", code=3, error="cliphist_watcher_inactive")

    def roundtrip(self, data, kind, mime):
        (self.root / "1").write_bytes(data)
        payload = self.request("inspect", "1")
        self.assertEqual(payload["payloadKind"], kind)
        self.assertEqual(payload["byteSize"], len(data))
        self.assertEqual(payload["mimeType"], mime)
        self.assertEqual(self.request("restore", "1")["mimeType"], mime)
        self.assertEqual((self.root / "copied").read_bytes(), data)
        self.assertEqual((self.root / "mime").read_text(), mime)
        return payload

    def test_literal_text_and_binary(self):
        text = "\ufeff \t<b>&amp;中文</b>\r\n\r" + "\U0001f600" * 262144 + "\n"
        info = self.roundtrip(text.encode(), "text", TEXT)
        self.assertEqual(info["characterCount"], len(text))
        self.assertEqual(info["textLineCount"], 4)
        self.assertEqual(info["lineCount"], 2)
        self.assertEqual(info["preview"], text[:4096])
        self.assertEqual(info["searchText"], text[:262144])
        self.assertTrue(info["textTruncated"])
        self.roundtrip(b"\xff\0\x01", "binary", "application/octet-stream")
        self.request("restore", "1", COPY_EXIT="7", code=1, error="wl_copy_failed")

    def test_files_and_cleanup(self):
        local = self.root / "example file.png"
        local.write_bytes(PNG)
        payload = f"cut\n{local.as_uri()}\nsmb://server/picture.png\n"
        info = self.roundtrip(payload.encode(), "file-list", "x-special/gnome-copied-files")
        self.assertEqual(info["fileOperation"], "cut")
        image, remote = info["files"]
        self.assertEqual(image["themeIcon"], "image-png")
        self.assertEqual(image["previewUrl"], local.as_uri())
        self.assertEqual(image["byteSize"], len(PNG))
        self.assertEqual(remote["metadataStatus"], "remote")
        self.assertEqual(remote["previewUrl"], "")
        local.unlink()
        missing = self.roundtrip(local.as_uri().encode(), "file", "text/uri-list")
        self.assertEqual(missing["files"][0]["metadataStatus"], "missing")
        self.roundtrip(str(local).encode(), "text", TEXT)
        info = self.roundtrip(PNG, "image", "image/png")
        preview = Path(unquote(urlsplit(info["previewUrl"]).path))
        self.assertEqual(preview.read_bytes(), PNG)
        self.assertEqual(preview.stat().st_mode & 0o777, 0o600)
        (self.root / "2").write_bytes(PNG)
        other = Path(unquote(urlsplit(self.request("inspect", "2")["previewUrl"]).path))
        self.request("delete", "1")
        self.assertFalse(preview.exists())
        self.assertTrue(other.exists())
        self.request("clear")
        self.assertFalse(other.exists())
        (self.root / "2").write_bytes(PNG[:16] + (20000).to_bytes(4, "big") + PNG[20:])
        self.request("inspect", "2", code=1, error="clipboard_image_decode_failed")


if __name__ == "__main__":
    unittest.main()
