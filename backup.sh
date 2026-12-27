#!/usr/bin/env bash

# dv0-sketchup-linux
# Author: dv0
# Version: v0.0.1
# Backup utility

set -euo pipefail
umask 077

STEAM_ROOT="${STEAM_ROOT:-$HOME/.steam/debian-installation}"
APP_ID="${APP_ID:-3407819991}"
PROTON_VERSION="GE-Proton9-27"

BACKUP_DIR="${1:-$HOME/dv0-backups}"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
ARCHIVE="$BACKUP_DIR/dv0-sketchup-linux-$TIMESTAMP.tar.gz"

PREFIX="$STEAM_ROOT/steamapps/compatdata/$APP_ID"
PROTON="$STEAM_ROOT/compatibilitytools.d/$PROTON_VERSION"

echo "======================================"
echo " dv0-sketchup-linux Backup Utility"
echo " Version: v0.0.1"
echo "======================================"

if pgrep -fi 'SketchUp.exe|sketchup_webhelper.exe|steamwebhelper|/steam/steam' >/dev/null; then
    echo "ERROR: Close SketchUp and Steam before backing up."
    exit 1
fi

if [[ ! -d "$PREFIX/pfx" ]]; then
    echo "ERROR: Proton prefix not found."
    exit 1
fi

if [[ ! -f "$PROTON/proton" ]]; then
    echo "ERROR: GE-Proton not found."
    exit 1
fi

FILES=(
    "$PREFIX"
    "$PROTON"
    "$HOME/.local/bin/sketchup2023"
    "$HOME/.local/bin/skp-thumbnailer"
    "$HOME/.local/share/applications/sketchup2023.desktop"
    "$HOME/.local/share/mime/packages/sketchup.xml"
    "$HOME/.local/share/thumbnailers/sketchup.thumbnailer"
)

for SIZE in 16 24 32 48 64 96 128 256 512; do
    ICON="$HOME/.local/share/icons/hicolor/${SIZE}x${SIZE}/apps/sketchup2023.png"

    if [[ -f "$ICON" ]]; then
        FILES+=("$ICON")
    fi
done

RELATIVE_FILES=()

for ITEM in "${FILES[@]}"; do
    if [[ ! -e "$ITEM" ]]; then
        echo "ERROR: Missing component: $ITEM"
        exit 1
    fi

    if [[ "$ITEM" != "$HOME/"* ]]; then
        echo "ERROR: Component is outside the home directory."
        exit 1
    fi

    RELATIVE_FILES+=("${ITEM#"$HOME/"}")
done

mkdir -p "$BACKUP_DIR"

echo
echo "Backup destination:"
echo "$ARCHIVE"
echo
echo "Available storage:"
df -h "$BACKUP_DIR"

echo
echo "Creating backup..."

trap 'rm -f -- "$ARCHIVE.partial"' EXIT

tar -czf "$ARCHIVE.partial" \
    -C "$HOME" \
    "${RELATIVE_FILES[@]}"

echo "Verifying archive readability..."

tar -tzf "$ARCHIVE.partial" >/dev/null

mv -- "$ARCHIVE.partial" "$ARCHIVE"

echo "Generating SHA256 checksum..."

(
    cd "$BACKUP_DIR"
    sha256sum "$(basename "$ARCHIVE")" \
        > "$(basename "$ARCHIVE").sha256"
)

echo
echo "Backup completed."
echo
ls -lh "$ARCHIVE" "$ARCHIVE.sha256"

echo
echo "Keep this archive private."
echo "Do not upload it to GitHub."
