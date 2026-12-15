#!/usr/bin/env python3
"""Inspect actual pacman artifacts and their declared runtime contracts."""

from pathlib import Path
import json
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]


def read(archive, path):
    return subprocess.check_output(["bsdtar", "-xOf", str(archive), path])


def metadata(payload):
    result = {}
    for line in payload.decode().splitlines():
        if " = " in line:
            key, value = line.split(" = ", 1)
            result.setdefault(key, []).append(value)
    return result


def main():
    manifest = json.loads((ROOT / "packaging/dependencies.json").read_text())
    expected_version = (ROOT / manifest["versionFile"]).read_text().strip()
    seen = set()
    for argument in sys.argv[1:]:
        path = Path(argument)
        info = metadata(read(path, ".PKGINFO"))
        name = info["pkgname"][0]
        if name.endswith("-debug"):
            continue
        if name not in manifest["packages"]:
            raise ValueError(f"Unexpected package: {name}")
        if name in seen:
            raise ValueError(f"Duplicate package output: {name}")
        seen.add(name)
        if info.get("arch") != [manifest["arch"]]:
            raise ValueError(f"Wrong package architecture: {name}")
        if info["pkgver"][0].rsplit("-", 1)[0] != expected_version:
            raise ValueError(f"Wrong package version: {name}")
        expected = {d["package"] for d in manifest["packages"][name]["runtime"]}
        if set(info.get("depend", [])) != expected:
            raise ValueError(f"Wrong runtime dependencies: {name}: {info.get('depend')}")
        files = set(subprocess.check_output(["bsdtar", "-tf", str(path)], text=True).splitlines())
        if any(f.startswith(("home/", "usr/local/", "usr/etc/")) for f in files):
            raise ValueError("Package writes outside the distribution layout")
        if name == "clavis-shell":
            optional = {
                f"{entry['package']}: {entry['purpose']}"
                for entry in manifest["packages"][name]["optional"]
            }
            if set(info.get("optdepend", [])) != optional:
                raise ValueError(f"Wrong optional dependencies: {name}: {info.get('optdepend')}")
            prefix = "etc/xdg/quickshell/clavis/"
            if read(path, prefix + "VERSION").decode().strip() != expected_version:
                raise ValueError("Wrong installed Clavis version")
            required = {
                prefix + "shell.qml",
                prefix + "AppShell.qml",
                prefix + "Common/generated/SearchCatalog.js",
                prefix + "licenses/Meteocons-MIT.txt",
                prefix + "licenses/M3Shapes-Apache-2.0.txt",
                prefix + "licenses/MaterialColorUtilities-Apache-2.0.txt",
                "usr/bin/clavis-mcu",
                "usr/lib/systemd/user/clavis-shell.service",
            }
            for module in (
                "Weather",
                "WeatherMap",
                "Cava",
                "Lyrics",
                "Runtime",
                "I18n",
                "Keyboard",
                "Niri",
                "Gamma",
                "Media",
                "DesktopCards",
                "M3Shapes",
                "Files",
                "WindowPreview",
            ):
                directory = f"usr/lib/qt6/qml/Clavis/{module}/"
                required.update(
                    {
                        directory + "qmldir",
                        directory + f"libClavis{module}.so",
                        directory + f"libClavis{module}plugin.so",
                        directory + f"Clavis{module}.qmltypes",
                    }
                )
            for style in ("fill", "flat", "line", "monochrome"):
                required.add(
                    prefix + "assets/icons/weather/meteocons/svg/" + style + "/not-available.svg"
                )
            required.add(prefix + "assets/icons/weather/meteocons/lottie/fill/not-available.json")
            if any(
                f.startswith(prefix + "scripts/" + group)
                for f in files
                for group in ("dev/", "ci/", "install/", "release.py", "check-package.py")
            ):
                raise ValueError("Development or release tools leaked into the installed shell")
            if not any(
                f.startswith(prefix + "assets/fonts/google-sans-flex/") and f.endswith(".ttf")
                for f in files
            ):
                raise ValueError("Missing bundled expressive font")
            if not any(
                f.startswith(prefix + "assets/fonts/simple-icons/") and f.endswith(".ttf")
                for f in files
            ):
                raise ValueError("Missing bundled brand icon font")
        else:
            raise ValueError(f"Unsupported package: {name}")
        if not required <= files:
            raise ValueError(f"Missing package resources: {sorted(required - files)}")
        if ".INSTALL" in files:
            raise ValueError(f"Unexpected post-install actions in {name}")
        print(f"Package verified: {name} {info['pkgver'][0]}")
    if seen != set(manifest["packages"]):
        raise ValueError(f"Missing package outputs: {set(manifest['packages']) - seen}")


if __name__ == "__main__":
    main()
