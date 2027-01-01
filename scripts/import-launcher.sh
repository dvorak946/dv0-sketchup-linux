#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
IFS= read -r DEFAULT_STEAM_ROOT < "$ROOT/steam-root.txt"
export STEAM_COMPAT_CLIENT_INSTALL_PATH="${STEAM_ROOT:-$DEFAULT_STEAM_ROOT}"
export STEAM_COMPAT_DATA_PATH="$ROOT/compatdata"
export PROTON_USE_WINED3D=1
export WINEDLLOVERRIDES="mfh264enc=;ucrtbase=n,b"
PROTON="$STEAM_COMPAT_CLIENT_INSTALL_PATH/compatibilitytools.d/GE-Proton9-27/proton"
SKETCHUP="$STEAM_COMPAT_DATA_PATH/pfx/drive_c/Program Files/SketchUp/SketchUp 2023"
ARGS=()
if [[ $# -gt 0 ]]; then
    [[ $# -eq 1 ]] || { echo "Open one SKP file at a time." >&2; exit 1; }
    FILE="$(realpath -e -- "$1")"
    ARGS=("Z:${FILE//\//\\}")
fi
cd -- "$SKETCHUP"
exec "$PROTON" run "$SKETCHUP/SketchUp.exe" "${ARGS[@]}"
