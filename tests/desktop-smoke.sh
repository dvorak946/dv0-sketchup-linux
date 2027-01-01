#!/usr/bin/env bash
# Uses actual shared-mime-info/xdg-mime, mock wrestool and a generated ICO (no proprietary binaries).
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
T="$(mktemp -d)"
trap 'rm -rf -- "$T"' EXIT
export HOME="$T/home space"
export XDG_DATA_HOME="$HOME/data space"
export XDG_CONFIG_HOME="$HOME/config space"
export XDG_CURRENT_DESKTOP=X-Cinnamon
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME/applications" "$T/bin"
export PATH="$T/bin:$PATH"
cat > "$XDG_DATA_HOME/applications/previous.desktop" <<'ENTRY'
[Desktop Entry]
Name=Previous
Type=Application
Exec=/usr/bin/true %f
MimeType=application/x-sketchup;
ENTRY
update-desktop-database "$XDG_DATA_HOME/applications"
xdg-mime default previous.desktop application/x-sketchup
export DV0_TEST_ICO="$T/test.ico"
python3 - <<'PY'
from PIL import Image
import os
im=Image.new("RGBA",(256,256),(5,10,200,255))
im.save(os.environ["DV0_TEST_ICO"],sizes=[(16,16),(32,32),(128,128),(256,256)])
PY
cat > "$T/bin/wrestool" <<'STUB'
#!/usr/bin/env bash
set -e
while [[ $# -gt 0 ]]; do
    if [[ "$1" == -o ]]; then cp "$DV0_TEST_ICO" "$2/SketchUp.exe_14_127.ico"; exit 0; fi
    shift
done
exit 1
STUB
chmod +x "$T/bin/wrestool"
touch "$T/SketchUp.exe"
mkdir -p "$T/path with spaces"
cp /usr/bin/true "$T/path with spaces/sketchup2023"
L="$T/path with spaces/sketchup2023"
bash "$ROOT/desktop.sh" "$L" --exe "$T/SketchUp.exe"
for n in 16 24 32 48 64 96 128 256 512; do
    test -f "$XDG_DATA_HOME/icons/hicolor/${n}x${n}/apps/dv0-sketchup-linux.png"
done
grep -Fx 'Icon=dv0-sketchup-linux' "$XDG_DATA_HOME/applications/dv0-sketchup-linux.desktop"
test "$(xdg-mime query default application/x-sketchup)" = dv0-sketchup-linux.desktop
python3 - "$T" <<'PY'
from pathlib import Path
from PIL import Image
import io,sys
p=Path(sys.argv[1])
b=io.BytesIO()
Image.new("RGB",(320,160),"blue").save(b,format="PNG")
(p/"test model.skp").write_bytes(b"\xff\xfe"+"SketchUp Model".encode("utf-16-le")+b"\0"*100+b.getvalue())
(p/"test model.skb").write_bytes((p/"test model.skp").read_bytes())
PY
# Actual installed engine with filename and XDG paths containing spaces.
for ext in skp skb; do
    /usr/bin/python3 "$XDG_DATA_HOME/dv0-sketchup-linux/skp-thumbnailer.py" "$T/test model.$ext" "$T/$ext.png" 128
    test -s "$T/$ext.png"
done
# Locally modified managed file must not be overwritten or removed.
M="$XDG_DATA_HOME/thumbnailers/dv0-sketchup-linux.thumbnailer"
printf '\n# local edit\n' >> "$M"
if bash "$ROOT/desktop.sh" "$L"; then echo "managed conflict test failed"; exit 1; fi
bash "$ROOT/uninstall.sh"
test -f "$M"
test -f "$XDG_DATA_HOME/applications/previous.desktop"
test "$(xdg-mime query default application/x-sketchup)" = previous.desktop
test -f "$T/test model.skp"
echo "PASS: mock icon extraction, actual installed thumbnail engine, path spaces, preserve modified files and previous default."
