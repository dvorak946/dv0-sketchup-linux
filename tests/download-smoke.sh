#!/usr/bin/env bash
# Test pinned download, checksum and refusal of corrupted downloads (no network).
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
T="$(mktemp -d)"
trap 'rm -rf -- "$T"' EXIT
export HOME="$T/home"
mkdir -p "$HOME" "$T/bin" "$T/upstream/GE-Proton9-27" "$T/steam/steamapps" "$T/steam2/steamapps"
touch "$T/steam/steam.sh" "$T/steam2/steam.sh"
printf '#!/bin/sh\nexit 0\n' > "$T/upstream/GE-Proton9-27/proton"
chmod +x "$T/upstream/GE-Proton9-27/proton"
(cd "$T/upstream"; tar -czf GE-Proton9-27.tar.gz GE-Proton9-27; sha512sum GE-Proton9-27.tar.gz > GE-Proton9-27.sha512sum)
export UPSTREAM="$T/upstream"
export PATH="$T/bin:$PATH"
printf '#!/bin/sh\nexit 1\n' > "$T/bin/pgrep"
cat > "$T/bin/curl" <<'STUB'
#!/usr/bin/env bash
set -e
while [[ $# -gt 0 ]]; do
    if [[ "$1" == -o ]]; then
        dest="$2"; url="$3"
        cp "$UPSTREAM/${url##*/}" "$dest"
        if [[ "${CORRUPT:-0}" == 1 && "$url" == *.tar.gz ]]; then echo bad >> "$dest"; fi
        exit
    fi
    shift
done
exit 1
STUB
chmod +x "$T/bin/"*
bash "$ROOT/install.sh" --prepare --skip-apt --steam-root "$T/steam"
test -x "$T/steam/compatibilitytools.d/GE-Proton9-27/proton"
if CORRUPT=1 bash "$ROOT/install.sh" --prepare --skip-apt --steam-root "$T/steam2"; then
    echo "corrupt download accepted"; exit 1
fi
test ! -e "$T/steam2/compatibilitytools.d/GE-Proton9-27"
test -z "$(find "$T/steam2/compatibilitytools.d" -mindepth 1 -print -quit)"
echo "PASS: simulated pinned download, SHA512 check, corrupt download rejection and cleanup."
