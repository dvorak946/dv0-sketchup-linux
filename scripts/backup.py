#!/usr/bin/env python3
"""Create a private v0.0.1-compatible archive from original/imported/restored layout."""
import argparse
from datetime import datetime
import hashlib
import os
from pathlib import Path
import shutil
import sys
import tarfile

from archive import inspect

PROTON = "GE-Proton9-27"
CANON = Path(".steam/debian-installation")
DEFAULT_APP = "3407819991"


def identify(installation):
    steam = Path(os.environ.get("STEAM_ROOT") or Path.home()/".steam/debian-installation")
    app = os.environ.get("APP_ID", DEFAULT_APP)
    if not app.isdigit():
        raise ValueError("APP_ID must be numeric")
    if installation:
        root = installation.resolve(strict=True)
        if (root/"compatdata/pfx").is_dir():
            steam = Path((root/"steam-root.txt").read_text().strip())
            compat = root/"compatdata"
            proton = steam/"compatibilitytools.d"/PROTON
        else:
            steam = root / CANON
            app = (root/"app-id.txt").read_text().strip() if (root/"app-id.txt").is_file() else app
            if not app.isdigit():
                raise ValueError("invalid app-id.txt")
            compat = steam/"steamapps/compatdata"/app
            proton = steam/"compatibilitytools.d"/PROTON
    else:
        compat = steam/"steamapps/compatdata"/app
        proton = steam/"compatibilitytools.d"/PROTON
    if not (compat/"pfx/system.reg").is_file() or not (proton/"proton").is_file():
        raise ValueError("working prefix or Proton missing")
    for f in ("SketchUp.exe", "ucrtbase.dll"):
        if not (compat/"pfx/drive_c/Program Files/SketchUp/SketchUp 2023"/f).is_file():
            raise ValueError(f"missing SketchUp component: {f}")
    return compat.absolute(), proton.absolute()


def entries(installation):
    compat, proton = identify(installation)
    # Canonical paths maintain the v0.0.1 restore format, independent of the source name.
    result = [(compat, CANON/"steamapps/compatdata"/DEFAULT_APP), (proton, CANON/"compatibilitytools.d"/PROTON)]
    home = Path.home()
    data = Path(os.environ.get("XDG_DATA_HOME") or home/".local/share")
    for rel in (".local/bin/sketchup2023", ".local/bin/skp-thumbnailer", ".local/share/applications/sketchup2023.desktop", ".local/share/mime/packages/sketchup.xml", ".local/share/thumbnailers/sketchup.thumbnailer"):
        p = home/rel
        if p.is_file() and not p.is_symlink():
            result.append((p, Path(rel)))
    for n in (16,24,32,48,64,96,128,256,512):
        rel = Path(f"icons/hicolor/{n}x{n}/apps/sketchup2023.png")
        p = data/rel
        if p.is_file() and not p.is_symlink():
            result.append((p, Path(".local/share")/rel))
    # Snapshot managed v0.0.3 desktop files privately. Restore regenerates paths instead
    # of activating these old desktop files; no global mimeapps or account config.
    extra = [
        "applications/dv0-sketchup-linux.desktop",
        "mime/packages/dv0-sketchup-linux.xml",
        "thumbnailers/dv0-sketchup-linux.thumbnailer",
        "dv0-sketchup-linux/skp-thumbnailer.py",
        "dv0-sketchup-linux/desktop-manifest.json",
    ]
    for n in (16,24,32,48,64,96,128,256,512):
        for kind, name in (("apps","dv0-sketchup-linux"),("mimetypes","application-x-sketchup"),("mimetypes","application-x-sketchup-backup")):
            extra.append(f"icons/hicolor/{n}x{n}/{kind}/{name}.png")
    for rel in extra:
        path = data/rel
        if path.is_file() and not path.is_symlink():
            result.append((path, Path(".local/share")/rel))
    return result


def main():
    os.umask(0o077)
    if os.geteuid() == 0:
        sys.exit("Run as a regular user")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", nargs="?", type=Path, default=Path.home()/"dv0-backups")
    parser.add_argument("--installation", type=Path)
    args = parser.parse_args()
    try:
        sources = entries(args.installation)
        dest = args.directory.resolve()
        for source, _ in sources:
            if dest.is_relative_to(source.resolve()):
                raise ValueError("backup destination must be outside source")
        dest.mkdir(parents=True, exist_ok=True)
        name = "dv0-sketchup-linux-" + datetime.now().strftime("%Y%m%d-%H%M%S-%f") + ".tar.gz"
        path = dest/name
        temp = dest/(name + ".partial")
        sidecar = Path(str(path) + ".sha256")
        if shutil.disk_usage(dest).free < 256*1024**2:
            raise ValueError("less than 256 MiB free space")
        print(f"Creating private backup: {path}", flush=True)
        try:
            with tarfile.open(temp, "x:gz", compresslevel=6) as tar:
                def safe_types(member):
                    return member if (member.isdir() or member.isfile() or member.issym() or member.islnk()) else None
                for source, arcname in sources:
                    tar.add(str(source), arcname=str(arcname), recursive=True, filter=safe_types)
            inspect(temp)
            with temp.open("rb") as f:
                digest = hashlib.file_digest(f, "sha256").hexdigest()
            # Check collision before renaming; timestamp includes microseconds.
            if sidecar.exists():
                raise ValueError("backup name collision")
            # Reserve name atomically, then replace our own empty placeholder.
            with path.open("xb"):
                pass
            try:
                temp.replace(path)
            except OSError:
                path.unlink(missing_ok=True)
                raise
            with sidecar.open("x") as f:
                f.write(f"{digest}  {name}\n")
            print(f"Backup completed: {path}\nChecksum: {sidecar}\nKeep both files private and on separate storage.")
        finally:
            temp.unlink(missing_ok=True)
    except (OSError, ValueError, tarfile.TarError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
