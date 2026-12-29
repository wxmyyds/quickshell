#!/usr/bin/env python3
"""Manage this checkout's Quickshell development link."""

import argparse
from contextlib import ExitStack
import errno
import os
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
MARKER = ".clavis-dev-dir"


def marker_value(directory):
    return os.fsencode(f"{ROOT}\n{directory}\n")


def create(link):
    missing = []
    for directory in link.parents:
        if directory.exists():
            break
        missing.append(directory)

    # Only mark directories we actually create. Unwind partial creation on error.
    with ExitStack() as rollback:
        for directory in reversed(missing):
            directory.mkdir(mode=0o700)
            rollback.callback(directory.rmdir)
            marker = directory / MARKER
            with marker.open("xb") as stream:
                rollback.callback(marker.unlink)
                stream.write(marker_value(directory))
        link.symlink_to(ROOT)
        rollback.pop_all()


def clean_parents(link):
    for directory in link.parents:
        if not directory.exists():
            continue
        marker = directory / MARKER
        if marker.is_symlink() or not marker.is_file():
            break
        if marker.read_bytes() != marker_value(directory):
            break
        marker.unlink()
        try:
            directory.rmdir()
        except OSError as error:
            # New siblings own a nonempty directory. For other failures retain
            # proof of ownership so a later remove can retry this directory.
            if error.errno == errno.ENOTEMPTY:
                continue
            with marker.open("xb") as stream:
                stream.write(marker_value(directory))
            raise


def points_here(link):
    try:
        target = link.readlink()
    except FileNotFoundError:
        return False
    except OSError as error:
        if error.errno == errno.EINVAL:
            raise ValueError("refusing to replace or remove a non-symlink") from error
        raise
    if (link.parent / target).resolve(strict=True) != ROOT:
        raise ValueError(f"refusing to replace or remove a link to {target}")
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("create", "remove"))
    args = parser.parse_args()
    config = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    if not config.is_absolute() or ".." in config.parts:
        parser.error("the configuration path must be absolute and contain no '..'")
    link = config / "quickshell/clavis"
    try:
        present = points_here(link)
        if args.action == "create":
            if not present:
                create(link)
            print(f"{link} -> {ROOT}")
        else:
            if present:
                link.unlink()
            clean_parents(link)
            print(f"Development link disabled: {link}")
    except (OSError, ValueError) as error:
        parser.exit(1, f"{link}: {error}\n")


if __name__ == "__main__":
    main()
