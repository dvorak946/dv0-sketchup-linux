#!/usr/bin/env bash
# Default: remove only managed desktop files. Opt-in: move a marked installation to Trash.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
[[ $EUID -ne 0 ]] || { echo "Run as a regular user."; exit 1; }
if [[ $# -eq 0 ]]; then
    exec python3 "$ROOT/scripts/desktop.py" uninstall
fi
if [[ $# -ne 2 || "$1" != --trash-installation ]]; then
    echo "Usage: bash uninstall.sh [--trash-installation INSTALL_DIRECTORY]"
    exit 1
fi
[[ ! -L "$2" ]] || { echo "Refusing symbolic-link installation path."; exit 1; }
DEST="$(realpath -e -- "$2")"
[[ -d "$DEST" && "$DEST" != / && "$HOME/" != "$DEST/"* && "$ROOT/" != "$DEST/"* ]] || { echo "Unsafe installation path."; exit 1; }
[[ -f "$DEST/.dv0-installation" && ! -L "$DEST/.dv0-installation" && "$(cat "$DEST/.dv0-installation")" == dv0-sketchup-linux-v0.0.3 && -x "$DEST/sketchup2023" ]] || { echo "Only marked v0.0.3 import/restore installations can be moved to Trash."; exit 1; }
[[ -d "$DEST/compatdata/pfx" || -d "$DEST/.steam/debian-installation/steamapps/compatdata" ]] || { echo "Cannot identify installation layout."; exit 1; }
if pgrep -fi 'SketchUp[.]exe|sketchup_webhelper|wineserver|wine64|steamwebhelper|/steam/steam' >/dev/null; then
    echo "Close SketchUp, Steam and Wine first."; exit 1
fi
command -v gio >/dev/null || { echo "gio is required; no permanent deletion fallback."; exit 1; }
echo "Move this entire installation to Trash: $DEST"
echo "Files stored INSIDE this directory, including any models or plugins, move with it."
echo "Back up your models first. Nothing outside this directory will be moved."
read -r -p "Type TRASH to continue: " ANSWER
[[ "$ANSWER" == TRASH ]] || { echo "Cancelled."; exit 0; }
# Remove desktop integration only when it is actually bound to the target.
STATE="${XDG_DATA_HOME:-$HOME/.local/share}/dv0-sketchup-linux/desktop-manifest.json"
if python3 - "$STATE" "$DEST/sketchup2023" <<'PY'
import json
from pathlib import Path
import sys
p=Path(sys.argv[1])
try:
    sys.exit(0 if json.loads(p.read_text()).get("launcher") == sys.argv[2] else 1)
except (OSError, ValueError):
    sys.exit(1)
PY
then
    python3 "$ROOT/scripts/desktop.py" uninstall
fi
gio trash -- "$DEST"
echo "Installation moved to Trash. No permanent deletion performed."
