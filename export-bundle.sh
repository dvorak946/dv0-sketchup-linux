#!/usr/bin/env bash
# Export only the program directory and built-in assets from a trusted local install.
set -euo pipefail
umask 077
[[ $# -ge 1 ]] || { echo "Usage: bash export-bundle.sh NEW_BUNDLE_DIR [WINE_PREFIX] [--plugins] [--user USER] [--rbz DIRECTORY]"; exit 1; }
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
[[ $EUID -ne 0 ]] || { echo "Run as a regular user."; exit 1; }
DEST="$(realpath -m -- "$1")"
shift
PFX="$HOME/.steam/debian-installation/steamapps/compatdata/3407819991/pfx"
if [[ $# -gt 0 && "$1" != --* ]]; then PFX="$1"; shift; fi
PFX="$(realpath -e -- "$PFX")"
PLUGINS=0
PLUGIN_ARGS=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --plugins) PLUGINS=1; shift ;;
        --user|--rbz) [[ $# -ge 2 ]] || exit 1; PLUGINS=1; PLUGIN_ARGS+=("$1" "$2"); shift 2 ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done
[[ ! -e "$DEST" && ! -L "$DEST" && -d "$(dirname -- "$DEST")" ]] || { echo "Choose a new directory with an existing parent."; exit 1; }
[[ "$DEST/" != "$PFX/"* ]] || { echo "Choose a destination outside the source prefix."; exit 1; }
if pgrep -fi 'SketchUp[.]exe|sketchup_webhelper|wineserver|wine64|steamwebhelper|/steam/steam' >/dev/null; then
    echo "Close SketchUp, Steam and Wine first."; exit 1
fi
PROGRAM="$PFX/drive_c/Program Files/SketchUp/SketchUp 2023"
ASSETS="$PFX/drive_c/ProgramData/SketchUp/SketchUp 2023/SketchUp"
for item in SketchUp.exe ucrtbase.dll; do
    [[ -f "$PROGRAM/$item" ]] || { echo "Missing: $PROGRAM/$item"; exit 1; }
done
for item in Materials Components Styles; do
    [[ -d "$ASSETS/$item" ]] || { echo "Missing: $ASSETS/$item"; exit 1; }
done
# Avoid copying account information from AppData, ProgramData license files or registry.
mkdir -- "$DEST"
mkdir -- "$DEST/Assets"
cp -r --no-preserve=mode,ownership -- "$PROGRAM" "$DEST/SketchUp 2023"
for item in Materials Components Styles; do
    cp -r --no-preserve=mode,ownership -- "$ASSETS/$item" "$DEST/Assets/"
done
if (( PLUGINS )); then
    python3 "$ROOT/scripts/bundle.py" export-plugins "$PFX" "$DEST" "${PLUGIN_ARGS[@]}"
fi
python3 "$ROOT/scripts/bundle.py" manifest "$DEST"
du -sh -- "$DEST"
echo "Keep this bundle private and copy it to external storage before reinstalling Linux."
echo "It contains proprietary files; do not upload it to GitHub."
