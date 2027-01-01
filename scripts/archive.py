#!/usr/bin/env python3
"""Inspect a trusted private backup before extraction and verify its sidecar."""
import argparse
import hashlib
from pathlib import Path, PurePosixPath
import re
import sys
import tarfile


def verify(path):
    line = Path(str(path) + ".sha256").read_text().strip()
    # GNU sha256sum format: digest, space, space or *, literal basename.
    match = re.fullmatch(r"([0-9a-fA-F]{64}) [ *](.+)", line)
    if not match or match[2] != path.name:
        raise ValueError("invalid checksum sidecar (expected archive basename)")
    with path.open("rb") as f:
        digest = hashlib.file_digest(f, "sha256").hexdigest()
    if digest != match[1].lower():
        raise ValueError("SHA256 mismatch")
    print("Archive SHA256: OK")


def inspect(path):
    # Absolute Wine symlinks are expected: never allow archive members to be written through them.
    with tarfile.open(path, "r:gz") as tar:
        names = {}
        count = 0
        total = 0
        for m in tar:
            p = PurePosixPath(m.name)
            if p.is_absolute() or ".." in p.parts or not p.parts:
                raise ValueError(f"unsafe archive path: {m.name}")
            if p.parts[0] not in {".steam", ".local"}:
                raise ValueError(f"unexpected archive root: {m.name}")
            if p in names:
                raise ValueError(f"duplicate archive path: {m.name}")
            if not (m.isdir() or m.isfile() or m.issym() or m.islnk()):
                raise ValueError(f"unsupported archive type: {m.name}")
            names[p] = m
            total += m.size
            count += 1
            if count > 500_000:
                raise ValueError("too many archive entries")
        for p, m in names.items():
            for parent in p.parents:
                if parent in names and not names[parent].isdir():
                    raise ValueError(f"archive entry descends through non-directory: {p}")
            if m.islnk():
                target = PurePosixPath(m.linkname)
                if target.is_absolute() or ".." in target.parts or target not in names or not names[target].isfile():
                    raise ValueError(f"unsafe hardlink: {p}")
        print(f"Archive inspection: {count} entries, {total} bytes of unpacked file data.")
        return total


def main():
    p = argparse.ArgumentParser()
    p.add_argument("archive", type=Path)
    p.add_argument("--destination-parent", type=Path)
    a = p.parse_args()
    try:
        verify(a.archive)
        size = inspect(a.archive)
        if a.destination_parent:
            import shutil
            if shutil.disk_usage(a.destination_parent).free < size + 256 * 1024**2:
                raise ValueError("insufficient free space for restore plus safety margin")
    except (OSError, ValueError, tarfile.TarError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
