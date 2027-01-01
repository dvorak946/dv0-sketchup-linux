#!/usr/bin/env bash
# Export only the program directory and built-in assets from a trusted local install.
set -euo pipefail
umask 077
[[ $# -ge 1 && $# -le 2 ]] || { echo "Usage: bash export-bundle.sh NEW_BUNDLE_DIR [WINE_PREFIX]"; exit 1; }
[[ $EUID -ne 0 ]] || { echo "Run as a regular user."; exit 1; }
DEST="$(realpath -m -- "$1")"
PFX="$(realpath -e -- "${2:-$HOME/.steam/debian-installation/steamapps/compatdata/3407819991/pfx}")"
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
du -sh -- "$DEST"
echo "Keep this bundle private and copy it to external storage before reinstalling Linux."
echo "It contains proprietary files; do not upload it to GitHub."
