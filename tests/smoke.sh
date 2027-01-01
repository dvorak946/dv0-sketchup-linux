#!/usr/bin/env bash
# Offline smoke tests. Fake Proton and fake PE files: no real installation or sudo.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
T="$(mktemp -d)"
trap 'rm -rf -- "$T"' EXIT
export HOME="$T/home"
export XDG_DATA_HOME="$HOME/.local/share"
mkdir -p "$HOME" "$T/bin"
export PATH="$T/bin:$PATH"
for f in "$ROOT"/*.sh "$ROOT"/scripts/*.sh; do bash -n "$f"; done
bash "$ROOT/install.sh" --help | grep -q -- '--import'
cat > "$T/bin/pgrep" <<'STUB'
#!/bin/bash
exit 1
STUB
cat > "$T/bin/file" <<'STUB'
#!/bin/bash
echo "PE32+ executable (DLL) x86-64, for MS Windows"
STUB
chmod +x "$T/bin/"*
S="$HOME/.steam/debian-installation"
P="$S/compatibilitytools.d/GE-Proton9-27"
mkdir -p "$S/steamapps/compatdata" "$P"
touch "$S/steam.sh"
cat > "$P/proton" <<'STUB'
#!/usr/bin/env bash
set -e
p="$STEAM_COMPAT_DATA_PATH/pfx"
case "$2" in
    wineboot.exe)
        mkdir -p "$p/drive_c/windows/system32"
        touch "$p/system.reg" "$p/user.reg"
        ;;
    *vc_redist.x64.exe)
        for name in mfc140u.dll msvcp140.dll vcruntime140.dll vcruntime140_1.dll; do
            touch "$p/drive_c/windows/system32/$name"
        done
        ;;
    *SketchUp.exe)
        printf '%s\n' "$@" > "$HOME/launch-args"
        ;;
    *) exit 1 ;;
esac
STUB
chmod +x "$P/proton"
OLD="$S/steamapps/compatdata/3407819991/pfx"
SRC="$OLD/drive_c/Program Files/SketchUp/SketchUp 2023"
ASSETS="$OLD/drive_c/ProgramData/SketchUp/SketchUp 2023/SketchUp"
mkdir -p "$SRC" "$ASSETS"/{Materials,Components,Styles}
touch "$SRC/SketchUp.exe" "$SRC/ucrtbase.dll" "$ASSETS/Materials/test.skm"
touch "$OLD/system.reg" "$OLD/user.reg"
touch "$T/vc_redist.x64.exe"
bash "$ROOT/export-bundle.sh" "$T/private bundle"
test -f "$T/private bundle/Assets/Materials/test.skm"
bash "$ROOT/install.sh" --prepare --skip-apt
bash "$ROOT/install.sh" --import "$T/private bundle" --skip-apt --vcredist "$T/vc_redist.x64.exe" --dest "$T/imported path"
test -f "$T/imported path/compatdata/pfx/drive_c/ProgramData/SketchUp/SketchUp 2023/SketchUp/Materials/test.skm"
(
    cd "$T"
    touch "sample file.skp"
    "$T/imported path/sketchup2023" "sample file.skp"
)
grep -Fx "Z:${T//\//\\}\\sample file.skp" "$HOME/launch-args"
if bash "$ROOT/install.sh" --import "$T/private bundle" --skip-apt --dest "$T/imported path"; then
    echo "Overwrite test failed"; exit 1
fi
if bash "$ROOT/install.sh" --import "$T/missing" --skip-apt; then
    echo "Missing source test failed"; exit 1
fi
# Simulate v0.0.1 archive and relocation.
mkdir -p "$P/files/share/wine/fonts" "$OLD/drive_c/windows/Fonts"
touch "$P/files/share/wine/fonts/arial.ttf"
ln -s "/home/old-user/.steam/debian-installation/compatibilitytools.d/GE-Proton9-27/files/share/wine/fonts/arial.ttf" "$OLD/drive_c/windows/Fonts/arial.ttf"
tar -czf "$T/backup.tar.gz" -C "$HOME" .steam/debian-installation/steamapps/compatdata/3407819991 .steam/debian-installation/compatibilitytools.d/GE-Proton9-27
(cd "$T"; sha256sum backup.tar.gz > backup.tar.gz.sha256)
printf 'y\n' | bash "$ROOT/install.sh" --restore "$T/backup.tar.gz" --skip-apt --dest "$T/restored path"
test -f "$T/restored path/.steam/debian-installation/steamapps/compatdata/3407819991/pfx/drive_c/windows/Fonts/arial.ttf"
(cd "$T"; "$T/restored path/sketchup2023" "sample file.skp")
grep -Fx "Z:${T//\//\\}\\sample file.skp" "$HOME/launch-args"
if command -v desktop-file-validate >/dev/null && command -v update-desktop-database >/dev/null; then
    bash "$ROOT/desktop.sh" "$T/imported path/sketchup2023"
    test -f "$XDG_DATA_HOME/applications/dv0-sketchup2023.desktop"
fi
echo "PASS: offline mock export, prepare, import, launch, overwrite protection, restore and relocation."
