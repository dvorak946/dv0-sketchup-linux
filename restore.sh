#!/usr/bin/env bash

# dv0-sketchup-linux
# Author: dv0
# Version: v0.0.3
# Isolated restore utility

set -euo pipefail
umask 077

if [[ $# -lt 1 || $# -gt 2 ]]; then
    echo "Usage: $0 <backup.tar.gz> [restore-directory]"
    exit 1
fi

ARCHIVE="$(realpath -- "$1")"
DEST="${2:-$HOME/dv0-sketchup-restored}"
DEST="$(realpath -m -- "$DEST")"

APP_ID="${APP_ID:-3407819991}"
[[ "$APP_ID" =~ ^[0-9]+$ ]] || { echo "Invalid APP_ID"; exit 1; }
[[ $EUID -ne 0 ]] || { echo "Run as a regular user."; exit 1; }
PROTON_VERSION="GE-Proton9-27"

echo "======================================"
echo " dv0-sketchup-linux Restore Utility"
echo " Version: v0.0.3"
echo " Mode: Isolated Restore"
echo "======================================"

if [[ ! -f "$ARCHIVE" ]]; then
    echo "ERROR: Backup archive not found."
    exit 1
fi

if [[ ! -f "$ARCHIVE.sha256" ]]; then
    echo "ERROR: SHA256 checksum file not found."
    exit 1
fi

if [[ -e "$DEST" || -L "$DEST" ]]; then
    echo "ERROR: Destination already exists."
    echo "$DEST"
    echo "Choose a new restore directory."
    exit 1
fi

if pgrep -fi 'SketchUp.exe|sketchup_webhelper|wineserver|wine64|steamwebhelper|/steam/steam' >/dev/null; then
    echo "ERROR: Close SketchUp, Wine, and Steam first."
    exit 1
fi

echo
echo "Verifying backup checksum and inspecting archive..."
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
python3 "$SCRIPT_DIR/scripts/archive.py" "$ARCHIVE" --destination-parent "$(dirname -- "$DEST")"

echo
echo "Restore destination:"
echo "$DEST"

echo
echo "Available storage:"
df -h "$(dirname "$DEST")"

echo
echo "Only restore archives you created and trust."
echo "The existing SketchUp installation will not be overwritten."

read -r -p "Continue? [y/N] " CONFIRM

if [[ "$CONFIRM" != "y" && "$CONFIRM" != "Y" ]]; then
    echo "Restore cancelled."
    exit 0
fi

mkdir -- "$DEST"

echo
echo "Extracting backup..."

tar -xzf "$ARCHIVE" \
    --no-same-owner --no-same-permissions \
    -C "$DEST"

ORIGINAL_STEAM_ROOT="${STEAM_ROOT:-$HOME/.steam/debian-installation}"
STEAM_ROOT="$DEST/.steam/debian-installation"
COMPAT="$STEAM_ROOT/steamapps/compatdata/$APP_ID"
PREFIX="$COMPAT/pfx"
PROTON="$STEAM_ROOT/compatibilitytools.d/$PROTON_VERSION/proton"
SKETCHUP="$PREFIX/drive_c/Program Files/SketchUp/SketchUp 2023"

echo
echo "Verifying restored components..."

for ITEM in \
    "$PROTON" \
    "$SKETCHUP/SketchUp.exe" \
    "$SKETCHUP/ucrtbase.dll" \
    "$PREFIX/user.reg" \
    "$PREFIX/system.reg"
do
    if [[ ! -f "$ITEM" ]]; then
        echo "ERROR: Missing restored component:"
        echo "$ITEM"
        exit 1
    fi
    if [[ "$(realpath -e -- "$ITEM")" != "$DEST/"* ]]; then
        echo "ERROR: Critical restored component points outside isolated destination: $ITEM"
        exit 1
    fi
done

echo
echo "Relocating Proton symbolic links..."

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

python3 "$SCRIPT_DIR/scripts/relocate-prefix.py" \
    "$PREFIX" \
    "$(dirname "$PROTON")"

echo
echo "Creating isolated launcher..."

printf '%s\n' "$ORIGINAL_STEAM_ROOT" > "$DEST/steam-root.txt"
printf '%s\n' "$APP_ID" > "$DEST/app-id.txt"
cat > "$DEST/sketchup2023" <<'LAUNCHER'
#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "$0")" && pwd -P)"

IFS= read -r DEFAULT_STEAM_ROOT < "$ROOT/steam-root.txt"
IFS= read -r DEFAULT_APP_ID < "$ROOT/app-id.txt"
export STEAM_COMPAT_CLIENT_INSTALL_PATH="${STEAM_ROOT:-$DEFAULT_STEAM_ROOT}"
export STEAM_COMPAT_DATA_PATH="$ROOT/.steam/debian-installation/steamapps/compatdata/${APP_ID:-$DEFAULT_APP_ID}"
export PROTON_USE_WINED3D=1
export WINEDLLOVERRIDES="mfh264enc=;ucrtbase=n,b"

PROTON="$ROOT/.steam/debian-installation/compatibilitytools.d/GE-Proton9-27/proton"

SKETCHUP="$STEAM_COMPAT_DATA_PATH/pfx/drive_c/Program Files/SketchUp/SketchUp 2023"

if [[ $# -gt 0 ]]; then
    [[ $# -eq 1 ]] || { echo "Open one SKP at a time." >&2; exit 1; }
    FILE="$(realpath -e -- "$1")"
    WINFILE="Z:${FILE//\//\\}"

    cd "$SKETCHUP"
    exec "$PROTON" run "$SKETCHUP/SketchUp.exe" "$WINFILE"
else
    cd "$SKETCHUP"
    exec "$PROTON" run "$SKETCHUP/SketchUp.exe"
fi
LAUNCHER

chmod +x "$DEST/sketchup2023"
printf 'dv0-sketchup-linux-v0.0.3\n' > "$DEST/.dv0-installation"

echo
echo "Restore extraction completed."
echo
echo "Restored installation size:"
du -sh "$DEST"

echo
echo "Test launcher:"
echo "$DEST/sketchup2023"

echo
echo "Desktop integration has not been activated."
echo "Runtime compatibility has not yet been verified."
