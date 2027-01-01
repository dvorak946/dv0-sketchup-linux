# dv0-sketchup-linux

Experimental tools for running a personally licensed SketchUp 2023 installation on Linux Mint through GE-Proton.

**v0.0.2 — Automated Environment Installer (experimental)**

## What it does

- Installs native Steam and Linux dependencies using APT.
- Downloads the pinned GE-Proton9-27 release and checks its upstream SHA512.
- Restores a private v0.0.1 backup, or imports your own SketchUp program files into a fresh prefix.
- Installs Microsoft Visual C++ x64 for the fresh-prefix route.
- Generates a standalone launcher and optionally a desktop menu entry.

No SketchUp binaries, proprietary Windows DLLs, license files or private backups are distributed.

## Quick start

On Linux Mint 22.x x86-64, install the appropriate GPU driver via Driver Manager, then:

```bash
sudo apt install git
git clone https://github.com/dvorak946/dv0-sketchup-linux.git
cd dv0-sketchup-linux
bash install.sh --prepare
```

If prompted, open Steam once, let it finish setup, close it, and rerun the command. No custom GPU driver is installed by the script. The installer expects native Steam, not Flatpak.

### Option A: restore a private backup (recommended)

```bash
bash install.sh --restore /path/to/backup.tar.gz
~/dv0-sketchup-restored/sketchup2023
```

Keep the corresponding .sha256 file next to the archive. This route uses the Proton runtime included in the archive; `--prepare` is optional.

### Option B: copy your existing SketchUp installation (experimental)

Before reinstalling Linux, on the old working system:

```bash
bash export-bundle.sh "/path/to/external-drive/SketchUp-bundle"
```

This defaults to the original project's Steam prefix. An optional second argument supplies another prefix path. The private bundle contains the program folder (including the known working native UCRT) and default Materials, Components and Styles. It is not a full Wine prefix or a license backup.

After reinstalling Linux:

```bash
bash install.sh --import "/path/to/external-drive/SketchUp-bundle"
~/dv0-sketchup-installed/sketchup2023
```

The Visual C++ installer requires interaction. You can also supply a trusted local redistributable via `--vcredist FILE`. Existing installations are not overwritten.

### Desktop menu shortcut

After testing the launcher, run one of:

```bash
bash desktop.sh "$HOME/dv0-sketchup-installed/sketchup2023"
# OR
bash desktop.sh "$HOME/dv0-sketchup-restored/sketchup2023"
```

This intentionally does not replace existing launcher entries, MIME associations or thumbnails.

See [REINSTALL.md](REINSTALL.md) for the short reinstall checklist and manual bundle layout.

## Verification and limits

- v0.0.1: real backup/restore and 10/10 functional tests passed on Linux Mint 22.2 Cinnamon X11, Intel i7-4510U, NVIDIA GeForce 840M, driver 535.274.02.
- Fresh GE-Proton9-27 prefix and Visual C++ installation were separately tested on that computer.
- v0.0.2: Bash syntax checks and offline mock export/import/restore/relocation/launcher tests passed (`bash tests/smoke.sh`).
- Real v0.0.2 APT/download/import flow, clean-OS restore, other computers and licensing/sign-in have **not** been validated. Older Proton may need adjustment for other GPUs.
- The v0.0.1 archive retains 125 known broken legacy Proton11 links. Its original backup script is only intended for the original installation layout.
- A valid SketchUp license is required; activation may be necessary.

This is an unofficial project by dv0, not affiliated with Trimble or Valve. Keep proprietary application folders and backups private.
