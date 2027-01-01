#!/usr/bin/env bash
# v0.0.3: backup original, imported or restored SketchUp installation.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
if pgrep -fi 'SketchUp[.]exe|sketchup_webhelper|wineserver|wine64|steamwebhelper|/steam/steam' >/dev/null; then
    echo "Close SketchUp, Wine and Steam first."; exit 1
fi
exec python3 "$ROOT/scripts/backup.py" "$@"
