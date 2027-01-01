#!/usr/bin/env bash
# Offline smoke tests. Fake Proton and fake PE files: no real installation or sudo.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
T="$(mktemp -d)"
trap 'rm -rf -- "$T"' EXIT
export HOME="$T/home"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_CURRENT_DESKTOP=X-Cinnamon
mkdir -p "$XDG_CONFIG_HOME"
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
        mkdir -p "$p/drive_c/windows/system32" "$p/drive_c/users/steamuser"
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
PLUGIN="$OLD/drive_c/users/steamuser/AppData/Roaming/SketchUp/SketchUp 2023/SketchUp/Plugins"
mkdir -p "$PLUGIN/example" "$T/rbz"
echo "# fake plugin" > "$PLUGIN/example.rb"
echo "settings" > "$PLUGIN/example/settings.json"
echo "private" > "$PLUGIN/example/activation.lic"
ln -s "$HOME/launch-args" "$PLUGIN/external.rb"
touch "$T/rbz/my-plugin.rbz"
touch "$T/vc_redist.x64.exe"
bash "$ROOT/export-bundle.sh" "$T/private bundle" --plugins --rbz "$T/rbz"
test -f "$T/private bundle/Plugins/example/settings.json"
test ! -e "$T/private bundle/Plugins/example/activation.lic"
test ! -L "$T/private bundle/Plugins/external.rb"
test -f "$T/private bundle/RBZ/my-plugin.rbz"
test -f "$T/private bundle/Assets/Materials/test.skm"
bash "$ROOT/install.sh" --prepare --skip-apt
bash "$ROOT/install.sh" --import "$T/private bundle" --skip-apt --vcredist "$T/vc_redist.x64.exe" --plugins --dest "$T/imported path"
test -f "$T/imported path/compatdata/pfx/drive_c/ProgramData/SketchUp/SketchUp 2023/SketchUp/Materials/test.skm"
test -f "$T/imported path/compatdata/pfx/drive_c/users/steamuser/AppData/Roaming/SketchUp/SketchUp 2023/SketchUp/Plugins/example.rb"
test -f "$T/imported path/RBZ/my-plugin.rbz"
if bash "$ROOT/plugins.sh" import "$T/private bundle" "$T/imported path/compatdata/pfx"; then
    echo "plugin overwrite test failed"; exit 1
fi
echo "changed" >> "$T/private bundle/Plugins/example.rb"
if python3 "$ROOT/scripts/bundle.py" verify "$T/private bundle"; then echo "tampering test failed"; exit 1; fi
bash "$ROOT/backup.sh" "$T/new-backups" --installation "$T/imported path"
NEW_ARCHIVE="$(find "$T/new-backups" -name '*.tar.gz' -print -quit)"
test -f "$NEW_ARCHIVE.sha256"
printf 'y\n' | bash "$ROOT/install.sh" --restore "$NEW_ARCHIVE" --skip-apt --dest "$T/new restored"
test -f "$T/new restored/.steam/debian-installation/steamapps/compatdata/3407819991/pfx/drive_c/users/steamuser/AppData/Roaming/SketchUp/SketchUp 2023/SketchUp/Plugins/example.rb"
(
    cd "$T"
    python3 -c 'from pathlib import Path; Path("sample file.skp").write_bytes(b"\xff\xfe\xff\x0e"+"SketchUp Model".encode("utf-16-le")+b"\0"*100)'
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
    test -f "$XDG_DATA_HOME/applications/dv0-sketchup-linux.desktop"
    test "$(xdg-mime query default application/x-sketchup)" = "dv0-sketchup-linux.desktop"
    test "$(xdg-mime query filetype "$T/sample file.skp")" = application/x-sketchup
    cp "$T/sample file.skp" "$T/sample.SKB"
    test "$(xdg-mime query filetype "$T/sample.SKB")" = application/x-sketchup-backup
    test -f "$XDG_DATA_HOME/thumbnailers/dv0-sketchup-linux.thumbnailer"
    bash "$ROOT/desktop.sh" "$T/imported path/sketchup2023"
    bash "$ROOT/uninstall.sh"
    test ! -f "$XDG_DATA_HOME/applications/dv0-sketchup-linux.desktop"
    test ! -f "$XDG_DATA_HOME/thumbnailers/dv0-sketchup-linux.thumbnailer"
    test -f "$T/imported path/sketchup2023"
    test -f "$T/sample file.skp"
fi
cat > "$T/bin/gio" <<'STUB'
#!/usr/bin/env bash
[[ "$1" == trash && "$2" == -- ]] || exit 1
mv -- "$3" "$3.mock-trash"
STUB
chmod +x "$T/bin/gio"
printf 'no\n' | bash "$ROOT/uninstall.sh" --trash-installation "$T/new restored"
test -d "$T/new restored"
printf 'TRASH\n' | bash "$ROOT/uninstall.sh" --trash-installation "$T/new restored"
test ! -e "$T/new restored"
test -d "$T/new restored.mock-trash"
test -f "$T/sample file.skp"
test -f "$OLD/system.reg"
echo "PASS: offline mock export, import, plugin migration, checksum, backup, restore, relocation, MIME registration and uninstall."
