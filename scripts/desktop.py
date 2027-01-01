#!/usr/bin/env python3
"""Install or remove only the per-user desktop integration managed by dv0."""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

APP = "dv0-sketchup-linux.desktop"
SKP = "application/x-sketchup"
SKB = "application/x-sketchup-backup"
ICON = "dv0-sketchup-linux"
DATA = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share").absolute()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config").absolute()
STATE = DATA / "dv0-sketchup-linux"
MANIFEST = STATE / "desktop-manifest.json"
MIME_XML = """<?xml version="1.0" encoding="UTF-8"?>
<mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">
  <mime-type type="application/x-sketchup">
    <comment>SketchUp Model</comment>
    <glob pattern="*.skp" weight="90"/>
    <icon name="application-x-sketchup"/>
  </mime-type>
  <mime-type type="application/x-sketchup-backup">
    <comment>SketchUp Backup Model</comment>
    <glob pattern="*.skb" weight="90"/>
    <icon name="application-x-sketchup-backup"/>
  </mime-type>
</mime-info>
"""


def run(*args, capture=False):
    return subprocess.run(args, check=True, text=True, stdout=subprocess.PIPE if capture else None).stdout


def digest(data):
    return hashlib.sha256(data).hexdigest()


def quote(path):
    s = str(path)
    if "\n" in s or "\r" in s:
        raise ValueError("newline in path")
    s = s.replace("\\", "\\\\").replace('"', '\\"').replace("`", "\\`").replace("$", "\\$").replace("%", "%%")
    return '"' + s.replace("\\", "\\\\") + '"'


def safe_path(rel):
    path = DATA / rel
    permitted = {
        "dv0-sketchup-linux/desktop-manifest.json", "dv0-sketchup-linux/skp-thumbnailer.py",
        "mime/packages/dv0-sketchup-linux.xml", f"applications/{APP}",
        "thumbnailers/dv0-sketchup-linux.thumbnailer",
    }
    if rel not in permitted and not re.fullmatch(
        r"icons/hicolor/(16|24|32|48|64|96|128|256|512)x(16|24|32|48|64|96|128|256|512)/(apps/dv0-sketchup-linux|mimetypes/application-x-sketchup(?:-backup)?)\.png", rel
    ):
        raise ValueError(f"unexpected managed path: {rel}")
    if Path(rel).is_absolute() or ".." in Path(rel).parts:
        raise ValueError("invalid managed path")
    # Never follow a symlink in a managed directory below XDG_DATA_HOME.
    for parent in (path, *path.parents):
        if parent == DATA:
            break
        if parent.is_symlink():
            raise ValueError(f"managed path is a symlink: {parent}")
    return path


def atomic_write(path, content, mode=0o644):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, prefix=".dv0-", delete=False) as f:
        tmp = Path(f.name)
        try:
            f.write(content)
            f.close()
            tmp.chmod(mode)
            os.replace(tmp, path)
        finally:
            tmp.unlink(missing_ok=True)


def read_manifest():
    safe_path("dv0-sketchup-linux/desktop-manifest.json")
    if MANIFEST.exists():
        info = json.loads(MANIFEST.read_text())
        if info.get("version") != 1 or not isinstance(info.get("files"), dict):
            raise ValueError("invalid desktop manifest")
        return info
    return {"version": 1, "files": {}, "previous_default": None}


def icons(exe):
    if not exe or not exe.is_file() or not shutil.which("wrestool"):
        return {}
    from PIL import Image
    result = {}
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["wrestool", "-x", "-t", "14", "-o", tmp, str(exe)], capture_output=True)
        candidates = []
        for item in Path(tmp).glob("*.ico"):
            try:
                with Image.open(item) as image:
                    sizes = image.ico.sizes()
                    biggest = max(sizes, key=lambda s: s[0]*s[1])
                    candidates.append((biggest[0]*biggest[1], item))
            except (OSError, ValueError, AttributeError):
                continue
        if not candidates:
            print("No usable icon group; using generic graphics icon.")
            return {}
        with Image.open(max(candidates, key=lambda entry: entry[0])[1]) as ico:
            ico_sizes = ico.ico.sizes()
            for n in (16, 24, 32, 48, 64, 96, 128, 256, 512):
                if (n,n) in ico_sizes:
                    image = ico.ico.getimage((n,n)).convert("RGBA")
                else:
                    image = ico.ico.getimage(max(ico_sizes, key=lambda s: s[0]*s[1])).convert("RGBA")
                    image.thumbnail((n,n), Image.Resampling.LANCZOS)
                    if image.size != (n,n):
                        canvas = Image.new("RGBA", (n,n))
                        canvas.alpha_composite(image, ((n-image.width)//2,(n-image.height)//2))
                        image = canvas
                buf = io.BytesIO()
                image.save(buf, format="PNG")
                for kind, name in (("apps", ICON), ("mimetypes","application-x-sketchup"), ("mimetypes","application-x-sketchup-backup")):
                    result[f"icons/hicolor/{n}x{n}/{kind}/{name}.png"] = buf.getvalue()
    return result


def refresh():
    run("update-mime-database", str(DATA / "mime"))
    run("update-desktop-database", str(DATA / "applications"))
    if shutil.which("gtk-update-icon-cache") and (DATA / "icons/hicolor").is_dir():
        subprocess.run(["gtk-update-icon-cache", "-f", "-t", str(DATA / "icons/hicolor")], check=False)


def current_default():
    return run("xdg-mime", "query", "default", SKP, capture=True).strip()


def install(args):
    launcher = args.launcher.resolve(strict=True)
    if not launcher.is_file() or not os.access(launcher, os.X_OK):
        raise ValueError("launcher is not executable")
    info = read_manifest()
    # Preserve original association on first install.
    if not args.no_default:
        previous = current_default()
        if previous != APP or info["previous_default"] is None:
            info["previous_default"] = "" if previous == APP else previous
    icon_files = icons(args.exe)
    # Retain previously extracted icons if the same helper is rerun without --exe.
    if not icon_files:
        for rel in info["files"]:
            if rel.startswith("icons/") and safe_path(rel).is_file():
                content = safe_path(rel).read_bytes()
                if digest(content) != info["files"][rel]:
                    raise ValueError(f"modified managed icon: {rel}")
                icon_files[rel] = content
    have_icons = bool(icon_files)
    helper = STATE / "skp-thumbnailer.py"
    files = {
        "dv0-sketchup-linux/skp-thumbnailer.py": Path(__file__).with_name("skp-thumbnailer.py").read_bytes(),
        "mime/packages/dv0-sketchup-linux.xml": MIME_XML.encode(),
        f"applications/{APP}": (
            "[Desktop Entry]\nType=Application\nName=SketchUp 2023 (dv0)\n"
            f"Exec={quote(launcher)} %f\nIcon={ICON if have_icons else 'applications-graphics'}\n"
            "Terminal=false\nCategories=Graphics;3DGraphics;\nStartupNotify=true\n"
            f"MimeType={SKP};\n"
        ).encode(),
        "thumbnailers/dv0-sketchup-linux.thumbnailer": (
            f"[Thumbnailer Entry]\nTryExec=/usr/bin/python3\nExec=/usr/bin/python3 {quote(helper)} %i %o %s\n"
            f"MimeType={SKP};{SKB};\n"
        ).encode(),
        **icon_files,
    }
    # Preflight every owned path; do not overwrite unrelated files or local modifications.
    for rel, content in files.items():
        p = safe_path(rel)
        if p.exists() and (not p.is_file() or digest(p.read_bytes()) not in {info["files"].get(rel), digest(content)}):
            raise ValueError(f"refusing to overwrite unmanaged/modified file: {p}")
    for rel in info["files"]:
        if rel not in files:
            p = safe_path(rel)
            if p.exists() and digest(p.read_bytes()) != info["files"][rel]:
                raise ValueError(f"modified managed file: {p}")
    # Validate desktop file before publishing anything.
    with tempfile.TemporaryDirectory() as tmp:
        entry = Path(tmp) / APP
        entry.write_bytes(files[f"applications/{APP}"])
        run("desktop-file-validate", str(entry))
    for rel, content in files.items():
        atomic_write(safe_path(rel), content, 0o755 if rel.endswith(".py") else 0o644)
    for rel in set(info["files"]) - set(files):
        safe_path(rel).unlink(missing_ok=True)
    info["files"] = {rel: digest(content) for rel, content in files.items()}
    info["launcher"] = str(launcher)
    atomic_write(MANIFEST, json.dumps(info, indent=2).encode(), 0o600)
    refresh()
    if not args.no_default:
        run("xdg-mime", "default", APP, SKP)
        if current_default() != APP:
            print("WARNING: desktop environment did not confirm the SKP default; use Nemo Open With.")
    print("Desktop integration installed. Reopen Nemo if MIME/thumbnail changes are not visible.")
    print("SKB previews are enabled; the backup type has no automatic open action.")


def remove_mime_reference(path):
    if not path.is_file() or path.is_symlink():
        return
    lines = path.read_text().splitlines(keepends=True)
    changed = False
    section = ""
    for i, line in enumerate(lines):
        if line.startswith("["):
            section = line.strip()
        if section in ("[Default Applications]", "[Added Associations]", "[Removed Associations]") and line.startswith(SKP+"="):
            key, val = line.rstrip("\n").split("=", 1)
            entries = val.split(";")
            if APP in entries:
                kept = [x for x in entries if x and x != APP]
                lines[i] = key+"="+";".join(kept)+";\n" if kept else ""
                changed = True
    if changed:
        atomic_write(path, "".join(lines).encode(), path.stat().st_mode & 0o777)


def uninstall():
    info = read_manifest()
    if not MANIFEST.exists():
        print("No v0.0.3 desktop integration installed.")
        return
    old_default = current_default() == APP
    # Only remove files whose bytes still match our manifest.
    modified = {}
    for rel, expected in info["files"].items():
        p = safe_path(rel)
        if not p.exists():
            continue
        if not p.is_file() or digest(p.read_bytes()) != expected:
            print(f"Kept modified file: {p}")
            modified[rel] = expected
        else:
            p.unlink()
    if modified:
        info["files"] = modified
        atomic_write(MANIFEST, json.dumps(info, indent=2).encode(), 0o600)
    else:
        MANIFEST.unlink()
    for folder in (CONFIG, DATA / "applications"):
        if folder.is_dir():
            for file in folder.glob("*mimeapps.list"):
                remove_mime_reference(file)
    refresh()
    prev = info.get("previous_default")
    if old_default and prev and prev != APP and re.fullmatch(r"[A-Za-z0-9_.-]+\.desktop", prev):
        try:
            run("xdg-mime", "default", prev, SKP)
        except subprocess.CalledProcessError:
            print(f"Previous association unavailable: {prev}")
    print("Removed managed desktop integration only. SketchUp, prefix, plugins and model files are unchanged.")


def main():
    if os.geteuid() == 0:
        sys.exit("Run as a regular desktop user.")
    p = argparse.ArgumentParser(description=__doc__)
    sub = p.add_subparsers(dest="command", required=True)
    i = sub.add_parser("install")
    i.add_argument("launcher", type=Path)
    i.add_argument("--exe", type=Path)
    i.add_argument("--no-default", action="store_true")
    sub.add_parser("uninstall")
    args = p.parse_args()
    try:
        install(args) if args.command == "install" else uninstall()
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())
