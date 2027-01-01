#!/usr/bin/env bash
# dv0-sketchup-linux v0.0.3 (experimental)
set -euo pipefail
umask 077
VERSION=GE-Proton9-27
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
die() { echo "ERROR: $*" >&2; exit 1; }
usage() {
    cat <<'HELP'
dv0-sketchup-linux v0.0.3 (experimental)

Usage:
  bash install.sh --prepare
  bash install.sh --restore ARCHIVE.tar.gz [--dest DIRECTORY]
  bash install.sh --import BUNDLE_DIRECTORY [--dest DIRECTORY]

Options:
  --skip-apt       Skip system package installation (already prepared).
  --steam-root DIR Use an existing native Steam installation.
  --vcredist FILE  Use a trusted local x64 VC++ installer for import.
  --desktop        Install desktop entry, SKP association and SKP/SKB thumbnails.
  --plugins        Import plugins from a trusted bundle (opt-in).
  --plugin-user USER  Select Wine user for plugin import.
  --help           Show help.

Import bundle layout:
  SketchUp 2023/SketchUp.exe
  SketchUp 2023/ucrtbase.dll
  Assets/Materials/
  Assets/Components/
  Assets/Styles/

Run as your normal user, not with sudo. Only APT uses sudo.
HELP
}
MODE=prepare
SOURCE=
DEST=
STEAM_ROOT="${STEAM_ROOT:-}"
VCREDIST=
SKIP_APT=0
DESKTOP=0
PLUGINS=0
PLUGIN_ARGS=()
[[ $# -gt 0 ]] || { usage; exit 0; }
case "$1" in
    --help|-h) usage; exit 0 ;;
    --prepare) shift ;;
    --restore|--import)
        MODE="${1#--}"
        [[ $# -ge 2 ]] || die "Missing source."
        SOURCE="$2"; shift 2 ;;
    *) usage >&2; exit 1 ;;
esac
while [[ $# -gt 0 ]]; do
    case "$1" in
        --skip-apt) SKIP_APT=1; shift ;;
        --desktop) DESKTOP=1; shift ;;
        --plugins) PLUGINS=1; shift ;;
        --plugin-user)
            [[ $# -ge 2 ]] || die "Missing plugin user"
            PLUGINS=1; PLUGIN_ARGS=(--user "$2"); shift 2 ;;
        --dest|--steam-root|--vcredist)
            [[ $# -ge 2 && -n "$2" ]] || die "Missing value for $1"
            case "$1" in
                --dest) DEST="$2" ;;
                --steam-root) STEAM_ROOT="$2" ;;
                --vcredist) VCREDIST="$2" ;;
            esac
            shift 2 ;;
        *) die "Unknown option: $1" ;;
    esac
done
[[ $EUID -ne 0 ]] || die "Run as a regular desktop user."
[[ "$(uname -m)" == x86_64 ]] || die "Only x86_64 is supported."
[[ $PLUGINS -eq 0 || "$MODE" == import ]] || die "--plugins requires --import."
[[ $DESKTOP -eq 0 || "$MODE" != prepare ]] || die "--desktop requires --import or --restore."
[[ -z "$VCREDIST" || "$MODE" == import ]] || die "--vcredist requires --import."
[[ -z "$DEST" || "$MODE" != prepare ]] || die "--dest requires --restore or --import."
if [[ "$MODE" != prepare ]]; then
    [[ -n "$DEST" ]] || {
        if [[ "$MODE" == restore ]]; then DEST="$HOME/dv0-sketchup-restored"
        else DEST="$HOME/dv0-sketchup-installed"; fi
    }
    DEST="$(realpath -m -- "$DEST")"
    [[ ! -e "$DEST" && ! -L "$DEST" ]] || die "Destination already exists: $DEST"
    [[ -d "$(dirname -- "$DEST")" ]] || die "Destination parent must exist."
    SOURCE="$(realpath -e -- "$SOURCE")" || die "Source not found."
    if [[ "$MODE" == restore ]]; then
        [[ -f "$SOURCE" && -f "$SOURCE.sha256" ]] || die "Archive and matching .sha256 required."
    else
        [[ -d "$SOURCE" ]] || die "Bundle directory not found."
        [[ "$DEST/" != "$SOURCE/"* ]] || die "Choose a destination outside the bundle."
        for item in 'SketchUp 2023/SketchUp.exe' 'SketchUp 2023/ucrtbase.dll'; do
            [[ -f "$SOURCE/$item" ]] || die "Missing bundle file: $item"
        done
        for name in Materials Components Styles; do
            [[ -d "$SOURCE/Assets/$name" ]] || die "Missing bundle directory: Assets/$name"
        done
    fi
fi
if [[ -n "$VCREDIST" ]]; then
    VCREDIST="$(realpath -e -- "$VCREDIST")" || die "VC++ installer not found."
    [[ -f "$VCREDIST" ]] || die "Invalid VC++ installer."
fi
if (( ! SKIP_APT )); then
    [[ -r /etc/os-release ]] || die "Cannot detect OS."
    # shellcheck disable=SC1091
    . /etc/os-release
    [[ "${ID:-}" == linuxmint ]] || die "Automatic APT setup is only intended for Linux Mint."
    echo "Installing native Steam and supporting packages (sudo required)..."
    sudo dpkg --add-architecture i386
    sudo apt-get update
    sudo apt-get install steam-installer git python3 curl wget ca-certificates file binutils \
        mesa-utils desktop-file-utils shared-mime-info python3-pil icoutils xdg-utils libglib2.0-bin \
        libgl1:i386 libgl1-mesa-dri:i386 libvulkan1:i386
fi
if [[ -z "$STEAM_ROOT" ]]; then
    for root in "$HOME/.steam/debian-installation" "$HOME/.local/share/Steam" "$HOME/.steam/steam"; do
        if [[ -d "$root/steamapps" && -f "$root/steam.sh" ]]; then
            STEAM_ROOT="$root"; break
        fi
    done
fi
if [[ -z "$STEAM_ROOT" || ! -f "$STEAM_ROOT/steam.sh" || ! -d "$STEAM_ROOT/steamapps" ]]; then
    echo "Open native Steam from the application menu, complete its first-run setup, then exit Steam."
    echo "Run this same installer command again (optionally add --skip-apt)."
    exit 1
fi
STEAM_ROOT="$(realpath -e -- "$STEAM_ROOT")"
export STEAM_ROOT
if pgrep -fi 'SketchUp[.]exe|sketchup_webhelper|wineserver|wine64|steamwebhelper|/steam/steam' >/dev/null; then
    die "Close SketchUp, Wine and Steam before continuing."
fi
if [[ "$MODE" == restore ]]; then
    bash "$SCRIPT_DIR/restore.sh" "$SOURCE" "$DEST"
    if [[ -x "$DEST/sketchup2023" ]]; then
        printf '\nLaunch: %q\n' "$DEST/sketchup2023"
        EXE="$DEST/.steam/debian-installation/steamapps/compatdata/${APP_ID:-3407819991}/pfx/drive_c/Program Files/SketchUp/SketchUp 2023/SketchUp.exe"
        if (( DESKTOP )); then bash "$SCRIPT_DIR/desktop.sh" "$DEST/sketchup2023" --exe "$EXE"
        else printf 'Optional desktop integration: bash %q %q --exe %q\n' "$SCRIPT_DIR/desktop.sh" "$DEST/sketchup2023" "$EXE"; fi
    fi
    exit 0
fi
TOOLS_DIR="$STEAM_ROOT/compatibilitytools.d"
PROTON="$TOOLS_DIR/$VERSION/proton"
if [[ ! -x "$PROTON" ]]; then
    [[ ! -e "$TOOLS_DIR/$VERSION" && ! -L "$TOOLS_DIR/$VERSION" ]] || die "Incomplete Proton installation; inspect it manually."
    mkdir -p "$TOOLS_DIR"
    PROTON_FREE="$(df -PB1 -- "$TOOLS_DIR" | awk 'NR==2 {print $4}')"
    [[ "$PROTON_FREE" =~ ^[0-9]+$ ]] && (( PROTON_FREE > 3221225472 )) || die "Need at least 3 GiB free for GE-Proton archive and extraction."
    TMP="$(mktemp -d "$TOOLS_DIR/.dv0-download.XXXXXX")"
    trap 'rm -rf -- "$TMP"' EXIT
    echo "Downloading pinned $VERSION from its upstream GitHub release..."
    BASE="https://github.com/GloriousEggroll/proton-ge-custom/releases/download/$VERSION"
    curl --fail --location --retry 2 --proto '=https' -o "$TMP/$VERSION.tar.gz" "$BASE/$VERSION.tar.gz"
    curl --fail --location --retry 2 --proto '=https' -o "$TMP/$VERSION.sha512sum" "$BASE/$VERSION.sha512sum"
    (
        cd "$TMP" || exit 1
        # Check only this archive; reject unexpected filenames in the manifest.
        read -r digest filename < "$VERSION.sha512sum" || { [[ -n "${digest:-}" && -n "${filename:-}" ]] || exit 1; }
        [[ "$digest" =~ ^[[:xdigit:]]{128}$ ]] || exit 1
        [[ "${filename#\*}" == "$VERSION.tar.gz" ]] || exit 1
        printf '%s  %s\n' "$digest" "$VERSION.tar.gz" | sha512sum -c - || exit 1
        tar -xzf "$VERSION.tar.gz" --no-same-owner || exit 1
        [[ -x "$VERSION/proton" ]] || exit 1
    ) || die "GE-Proton checksum or extraction failed."
    mv -T --no-clobber "$TMP/$VERSION" "$TOOLS_DIR/$VERSION"
    [[ ! -e "$TMP/$VERSION" ]] || die "GE-Proton destination appeared during setup."
    rm -rf -- "$TMP"
    trap - EXIT
fi
[[ -x "$PROTON" ]] || die "GE-Proton executable not found."
echo "Ready: $PROTON"
if [[ "$MODE" == prepare ]]; then
    echo "Linux environment prepared. Use --restore or --import when your private files are ready."
    exit 0
fi

file "$SOURCE/SketchUp 2023/SketchUp.exe" | grep -q 'PE32+.*x86-64' || die "Expected a Windows x64 SketchUp executable."
file "$SOURCE/SketchUp 2023/ucrtbase.dll" | grep -q 'PE32+.*x86-64' || die "Expected a Windows x64 UCRT DLL."
if LC_ALL=C strings -el "$SOURCE/SketchUp 2023/ucrtbase.dll" | grep -Ei 'Wine CRT library|Wine runtime library|Wine project authors' > /dev/null; then
    die "Wine builtin UCRT detected; provide your known working native DLL."
fi

python3 "$SCRIPT_DIR/scripts/bundle.py" verify "$SOURCE"
# Space check: actual bundle bytes plus 1.5 GiB for initialized prefix/runtime/temp files.
NEEDED="$(du -sb -- "$SOURCE" | cut -f1)"
AVAILABLE="$(df -PB1 -- "$(dirname -- "$DEST")" | awk 'NR==2 {print $4}')"
[[ "$AVAILABLE" =~ ^[0-9]+$ && "$NEEDED" =~ ^[0-9]+$ ]] || die "Cannot determine available disk space."
(( AVAILABLE > NEEDED + 1610612736 )) || die "Insufficient disk space for import (bundle plus 1.5 GiB)."
# Never reuse an existing prefix or modify the original application.
mkdir -- "$DEST"
mkdir -- "$DEST/compatdata" "$DEST/installers" "$DEST/logs"
export STEAM_COMPAT_CLIENT_INSTALL_PATH="$STEAM_ROOT"
export STEAM_COMPAT_DATA_PATH="$DEST/compatdata"
export PROTON_USE_WINED3D=1
unset WINEPREFIX WINEDLLOVERRIDES
echo "Initializing an independent Proton prefix..."
"$PROTON" run wineboot.exe -u 2>&1 | tee "$DEST/logs/wineboot.log"
PFX="$STEAM_COMPAT_DATA_PATH/pfx"
[[ -f "$PFX/system.reg" && -d "$PFX/drive_c" ]] || die "Prefix creation failed."
if [[ -z "$VCREDIST" ]]; then
    VCREDIST="$DEST/installers/vc_redist.x64.exe"
    curl --fail --location --retry 2 --proto '=https' -o "$VCREDIST" https://aka.ms/vs/17/release/vc_redist.x64.exe
fi
echo "Complete the Microsoft Visual C++ installer window and accept its license."
"$PROTON" run "$VCREDIST" 2>&1 | tee "$DEST/logs/vcredist.log"
for name in mfc140u.dll msvcp140.dll vcruntime140.dll vcruntime140_1.dll; do
    [[ -f "$PFX/drive_c/windows/system32/$name" ]] || die "VC++ runtime missing: $name"
done
SKETCHUP="$PFX/drive_c/Program Files/SketchUp/SketchUp 2023"
ASSETS="$PFX/drive_c/ProgramData/SketchUp/SketchUp 2023/SketchUp"
mkdir -p -- "$SKETCHUP" "$ASSETS"
cp -r --no-preserve=mode,ownership -- "$SOURCE/SketchUp 2023/." "$SKETCHUP/"
for name in Materials Components Styles; do
    cp -r --no-preserve=mode,ownership -- "$SOURCE/Assets/$name" "$ASSETS/"
done
if (( PLUGINS )); then
    python3 "$SCRIPT_DIR/scripts/bundle.py" import-plugins "$SOURCE" "$PFX" "${PLUGIN_ARGS[@]}"
fi
if [[ -d "$SOURCE/RBZ" ]]; then
    cp -r --no-preserve=mode,ownership -- "$SOURCE/RBZ" "$DEST/RBZ"
    echo "RBZ collection copied; install trusted files using Extension Manager."
fi
# The launcher retains the detected native Steam path, without hardcoding a username.
printf '%s\n' "$STEAM_ROOT" > "$DEST/steam-root.txt"
cp -- "$SCRIPT_DIR/scripts/import-launcher.sh" "$DEST/sketchup2023"
chmod u+x "$DEST/sketchup2023"
printf 'dv0-sketchup-linux-v0.0.3\n' > "$DEST/.dv0-installation"
echo "Import complete. This route is experimental; sign in/activate normally if prompted."
printf 'Launch: %q\n' "$DEST/sketchup2023"
if (( DESKTOP )); then
    bash "$SCRIPT_DIR/desktop.sh" "$DEST/sketchup2023" --exe "$SKETCHUP/SketchUp.exe"
else
    printf 'Optional desktop integration: bash %q %q --exe %q\n' "$SCRIPT_DIR/desktop.sh" "$DEST/sketchup2023" "$SKETCHUP/SketchUp.exe"
fi
