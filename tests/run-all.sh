#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
for f in "$ROOT"/*.sh "$ROOT"/scripts/*.sh "$ROOT"/tests/*.sh; do bash -n "$f"; done
python3 -m py_compile "$ROOT"/scripts/*.py "$ROOT"/tests/*.py
python3 "$ROOT/tests/test_archive.py"
python3 "$ROOT/tests/test_thumbnailer.py"
bash "$ROOT/tests/download-smoke.sh"
bash "$ROOT/tests/smoke.sh"
bash "$ROOT/tests/desktop-smoke.sh"
echo "ALL OFFLINE TESTS PASSED"
