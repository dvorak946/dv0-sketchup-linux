#!/usr/bin/env bash
# Create a per-user menu entry only; do not replace existing associations.
set -euo pipefail
[[ $# -eq 1 ]] || { echo "Usage: bash desktop.sh /path/to/sketchup2023"; exit 1; }
[[ $EUID -ne 0 ]] || { echo "Run as a regular user."; exit 1; }
LAUNCHER="$(realpath -e -- "$1")"
[[ -x "$LAUNCHER" && -f "$LAUNCHER" ]] || { echo "Launcher not executable."; exit 1; }
DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
mkdir -p -- "$DIR"
ENTRY="$DIR/dv0-sketchup2023.desktop"
python3 - "$LAUNCHER" "$ENTRY" <<'PY'
import sys
from pathlib import Path
launcher, entry = sys.argv[1:]
if any(c in launcher for c in '\n\r'):
    sys.exit("Unsupported newline in launcher path")
# Escape Exec field quoting, percent codes and desktop-entry string escapes.
quoted = launcher.replace('\\', '\\\\').replace('"', '\\"').replace('`', '\\`').replace('$', '\\$').replace('%', '%%')
quoted = quoted.replace('\\', '\\\\')
content = f"""[Desktop Entry]
Type=Application
Name=SketchUp 2023 (dv0)
Exec="{quoted}" %f
Icon=applications-graphics
Terminal=false
Categories=Graphics;3DGraphics;
StartupNotify=true
"""
p = Path(entry)
try:
    with p.open('x') as f:
        f.write(content)
except FileExistsError:
    if p.is_symlink() or p.read_text() != content:
        sys.exit(f"Menu entry already exists: {p}; inspect it manually.")
print(p)
PY
desktop-file-validate "$ENTRY"
update-desktop-database "$DIR"
echo "Menu entry created. File associations and thumbnails are not changed."
