#!/usr/bin/env bash
set -euo pipefail
umask 077
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
[[ $EUID -ne 0 ]] || { echo "Run as a regular user."; exit 1; }
if [[ $# -lt 3 ]]; then
    echo "Usage: bash plugins.sh export PREFIX NEW_BUNDLE [--user USER] [--rbz DIRECTORY]"
    echo "       bash plugins.sh import BUNDLE PREFIX [--user USER]"
    exit 1
fi
if pgrep -fi 'SketchUp[.]exe|sketchup_webhelper|wineserver|wine64|steamwebhelper|/steam/steam' >/dev/null; then
    echo "Close SketchUp, Wine and Steam first."; exit 1
fi
MODE="$1"; shift
case "$MODE" in
    export)
        PFX="$(realpath -e -- "$1")"; DEST="$(realpath -m -- "$2")"; shift 2
        [[ "$DEST/" != "$PFX/"* && ! -e "$DEST" && ! -L "$DEST" ]] || { echo "Choose a new directory outside prefix."; exit 1; }
        mkdir -- "$DEST"
        python3 "$ROOT/scripts/bundle.py" export-plugins "$PFX" "$DEST" "$@"
        python3 "$ROOT/scripts/bundle.py" manifest "$DEST"
        echo "Keep this private. Plugin folders may contain personal settings."
        ;;
    import)
        BUNDLE="$(realpath -e -- "$1")"; PFX="$(realpath -e -- "$2")"; shift 2
        python3 "$ROOT/scripts/bundle.py" verify "$BUNDLE"
        python3 "$ROOT/scripts/bundle.py" import-plugins "$BUNDLE" "$PFX" "$@"
        echo "Install any supplied RBZ files yourself using Extension Manager; reactivate plugins normally."
        ;;
    *) echo "Unknown mode: $MODE"; exit 1 ;;
esac
