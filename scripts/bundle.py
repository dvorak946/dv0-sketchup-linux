#!/usr/bin/env python3
"""Private bundle integrity and plugin migration utilities."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import sys

MANIFEST = "bundle.sha256.json"
PLUGIN_PATH = Path("AppData/Roaming/SketchUp/SketchUp 2023/SketchUp/Plugins")
# Only obvious sensitive data is excluded; arbitrary third-party data cannot be classified reliably.
PRIVATE_EXT = {".lic", ".key", ".pem", ".p12", ".pfx", ".log", ".tmp", ".kdbx"}
PRIVATE_NAMES = {"license", "licenses", "credentials", "credential", "tokens", "token", "auth", "passwords", "secrets"}


def check_inside(child, parent):
    if not child.resolve().is_relative_to(parent.resolve()):
        raise ValueError(f"path escapes selected directory: {child}")


def user_dir(prefix, user=None):
    base = prefix / "drive_c/users"
    check_inside(base, prefix)
    if not base.is_dir():
        raise ValueError("Wine user folders not initialized; run SketchUp and close it, then retry")
    if user:
        if Path(user).name != user or user in (".", ".."):
            raise ValueError("invalid Wine user")
        chosen = base / user
        check_inside(chosen, prefix)
        if not chosen.is_dir():
            raise ValueError(f"unknown Wine user: {user}")
        return chosen
    users = sorted(p for p in base.iterdir() if p.is_dir() and not p.is_symlink() and p.name.lower() not in {"public", "default", "all users", "default user"})
    existing = [p for p in users if (p / PLUGIN_PATH).is_dir()]
    if len(existing) == 1:
        return existing[0]
    if len(existing) > 1:
        raise ValueError("multiple users have plugins; specify --user")
    if len(users) == 1:
        return users[0]
    if not users:
        raise ValueError("no Wine user found")
    raise ValueError("multiple Wine users; specify --user")


def source_files(root, filter_private=False):
    if not root.is_dir() or root.is_symlink():
        raise ValueError(f"not a normal directory: {root}")
    for base, dirs, files in os.walk(root, followlinks=False):
        relative = Path(base).relative_to(root)
        for name in list(dirs):
            p = Path(base)/name
            if p.is_symlink() or (filter_private and excluded(p)):
                dirs.remove(name)
                print(f"Skipped: {relative/name}")
        for name in sorted(files):
            p = Path(base)/name
            if p.is_symlink() or not p.is_file() or (filter_private and excluded(p)):
                print(f"Skipped: {relative/name}")
                continue
            yield relative/name


def excluded(p):
    n = p.name.lower()
    return p.suffix.lower() in PRIVATE_EXT or n in PRIVATE_NAMES or p.stem.lower() in PRIVATE_NAMES


def copy_private(src, dest, filter_private=False):
    files = list(source_files(src, filter_private))
    if dest.is_symlink() or (dest.exists() and not dest.is_dir()):
        raise ValueError(f"not a directory: {dest}")
    for rel in files:
        p = dest / rel
        check_inside(p, dest)
        if p.exists() or p.is_symlink() or any(a.is_symlink() for a in p.parents if a != dest and a.is_relative_to(dest)):
            raise ValueError(f"refusing to overwrite/follow: {p}")
        for a in p.parents:
            if a == dest:
                break
            if a.exists() and not a.is_dir():
                raise ValueError(f"not a directory: {a}")
    dest.mkdir(parents=True, exist_ok=True)
    for rel in files:
        p = dest / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        with (src/rel).open("rb") as i, p.open("xb") as o:
            shutil.copyfileobj(i, o)
        p.chmod(0o600 | ((src/rel).stat().st_mode & 0o100))
    return len(files)


def hashes(root):
    result = {}
    for p in sorted(root.rglob("*")):
        if p.is_symlink():
            raise ValueError(f"bundle contains symlink: {p}")
        if p.is_dir():
            continue
        if not p.is_file():
            raise ValueError(f"unsupported bundle entry: {p}")
        rel = p.relative_to(root).as_posix()
        if rel == MANIFEST:
            continue
        with p.open("rb") as f:
            result[rel] = hashlib.file_digest(f, "sha256").hexdigest()
    return result


def manifest(root):
    p = root / MANIFEST
    with p.open("x") as f:
        json.dump({"schema": 1, "files": hashes(root)}, f, indent=2)
        f.write("\n")
    print(f"SHA256 manifest created: {p}")


def verify(root):
    p = root / MANIFEST
    if p.is_symlink():
        raise ValueError("manifest is a symlink")
    if not p.exists():
        # Old v0.0.2 bundles had no manifest, but still reject symlinks/special files.
        for item in root.rglob("*"):
            if item.is_symlink() or (not item.is_file() and not item.is_dir()):
                raise ValueError(f"unsupported old bundle entry: {item}")
        print("WARNING: v0.0.2/manual bundle has no SHA256 manifest.")
        return
    data = json.loads(p.read_text())
    if data.get("schema") != 1 or data.get("files") != hashes(root):
        raise ValueError("bundle SHA256 verification failed; files missing, modified or added")
    print("Bundle SHA256 verification passed.")


def export_plugins(prefix, destination, user, rbz=None, optional=False):
    try:
        src = user_dir(prefix, user) / PLUGIN_PATH
    except ValueError:
        if optional and not (prefix / "drive_c/users").exists():
            print("No initialized Wine user; no plugins exported.")
            return
        raise
    check_inside(src, prefix)
    if src.exists():
        count = copy_private(src, destination / "Plugins", True)
        print(f"Exported {count} plugin files (private).")
    else:
        print("No installed plugins found.")
    if rbz:
        if not rbz.is_dir():
            raise ValueError("RBZ collection directory missing")
        target = destination / "RBZ"
        for source in sorted(rbz.iterdir()):
            if source.is_file() and not source.is_symlink() and source.suffix.lower() == ".rbz":
                target.mkdir(exist_ok=True)
                with source.open("rb") as i, (target / source.name).open("xb") as o:
                    shutil.copyfileobj(i,o)
        print("RBZ collection copied, not executed.")


def import_plugins(bundle, prefix, user):
    src = bundle / "Plugins"
    if src.is_dir():
        dest = user_dir(prefix, user) / PLUGIN_PATH
        check_inside(dest, prefix)
        # Whole tree preflight; don't merge matching files.
        print(f"Imported {copy_private(src, dest, True)} plugin files.")
    else:
        print("No plugin folder in bundle.")


def main():
    os.umask(0o077)
    p = argparse.ArgumentParser(description=__doc__)
    sub = p.add_subparsers(dest="command", required=True)
    for name in ("manifest", "verify"):
        s = sub.add_parser(name)
        s.add_argument("bundle", type=Path)
    e = sub.add_parser("export-plugins")
    e.add_argument("prefix", type=Path)
    e.add_argument("bundle", type=Path)
    e.add_argument("--user")
    e.add_argument("--rbz", type=Path)
    e.add_argument("--optional", action="store_true")
    i = sub.add_parser("import-plugins")
    i.add_argument("bundle", type=Path)
    i.add_argument("prefix", type=Path)
    i.add_argument("--user")
    args = p.parse_args()
    try:
        if args.command == "export-plugins":
            export_plugins(args.prefix.resolve(), args.bundle.resolve(), args.user, args.rbz, args.optional)
        elif args.command == "import-plugins":
            import_plugins(args.bundle.resolve(), args.prefix.resolve(), args.user)
        else:
            globals()[args.command](args.bundle.resolve())
    except (OSError, ValueError, KeyError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    if os.geteuid() == 0:
        sys.exit("Run as a regular user")
    sys.exit(main())
