#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
if [[ $# -lt 1 ]]; then
    echo "Usage: bash desktop.sh LAUNCHER [--exe WINDOWS_EXE] [--no-default]"
    exit 1
fi
exec python3 "$ROOT/scripts/desktop.py" install "$@"
