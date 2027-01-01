# dv0-sketchup-linux

**v0.0.3 — Desktop Integration & Migration (experimental pre-release)**

Run a personally licensed SketchUp 2023 installation on Linux Mint through GE-Proton9-27. This repository distributes utility scripts only.

## After reinstalling Linux Mint

Install the appropriate graphics driver in Driver Manager, reboot if required, then:

```bash
sudo apt install git
git clone -b v0.0.3 https://github.com/dvorak946/dv0-sketchup-linux.git
cd dv0-sketchup-linux
```

Choose one private recovery method. The installer prepares dependencies automatically, including native Steam and supporting libraries. If it asks you to open Steam for first-run setup, do so, exit Steam, and repeat the command. No automatic NVIDIA/PRIME driver changes.

### A. Restore your full backup (recommended)

```bash
bash install.sh --restore "/path/to/backup.tar.gz" --desktop
"$HOME/dv0-sketchup-restored/sketchup2023"
```

Keep the matching .sha256 file beside the archive. The archive contains Proton; no separate Proton download is required. The full archive may contain account data and plugin licenses, so keep it private.

### B. Import your own SketchUp program and plugins (experimental)

Before formatting your current system, with SketchUp, Steam and Wine closed:

```bash
bash export-bundle.sh "/path/to/external-drive/SketchUp-bundle" --plugins
```

To include a collection of downloaded RBZ files (optional), add `--rbz "/path/to/RBZ-folder"`. An optional prefix path can follow the bundle destination; see REINSTALL.md.

On the newly installed system:

```bash
bash install.sh --import "/path/to/external-drive/SketchUp-bundle" --plugins --desktop
"$HOME/dv0-sketchup-installed/sketchup2023"
```

The import initializes an independent prefix, installs VC++ x64, then copies your program, native UCRT and built-in assets. Complete the Microsoft installer UI. Plugins are opt-in and RBZ archives are only copied; install trusted RBZ files using SketchUp Extension Manager. Normal license activation may be required.

The destination must not exist. Use `--dest NEW_DIRECTORY` to choose another. `--skip-apt` skips package setup if already completed; `--vcredist FILE` accepts a trusted local VC++ installer. To prepare Linux and Proton only, run `bash install.sh --prepare`.

## Desktop integration

`--desktop` installs a launcher, optional original icon extraction, SKP MIME association and SKP/SKB thumbnailer for the current user. It changes the SKP default application; omit this option when testing an isolated install. It never modifies the original launcher files.

You can also activate an existing launcher:

```bash
bash desktop.sh "/path/to/sketchup2023" --exe "/path/to/SketchUp.exe"
```

Use `--no-default` to register without changing the default SKP opener. Restart Nemo if necessary, enable thumbnails in its preferences, and ensure its file-size limit permits the model. The engine reads the embedded PNG preview near the beginning of an SKP/SKB, without Wine or SketchUp. It does not render geometry, generate a new preview, or alter models. SKB is registered for preview only (no automatic opening of backup files). Invalid, unsupported, or absent previews produce no thumbnail.

## Backup / uninstall

```bash
# Original Steam-prefix installation:
bash backup.sh "/path/to/external-drive"

# New isolated import (or restored installation):
bash backup.sh "/path/to/external-drive" --installation "$HOME/dv0-sketchup-installed"

# Remove only managed desktop integration:
bash uninstall.sh
```

The uninstall script restores the previous SKP default when possible and preserves modified files. Optional `bash uninstall.sh --trash-installation DIRECTORY` asks for confirmation and moves a marked v0.0.3 installation to desktop Trash (no permanent deletion). Save model files outside the installation first. It does not remove Steam or shared Proton.

See [REINSTALL.md](REINSTALL.md) for bundle and plugin details and [TESTING.md](TESTING.md) for verification.

## Status and limits

- v0.0.1 real restore passed 10 functional checks on Linux Mint 22.2 Cinnamon X11 / i7-4510U / NVIDIA GeForce 840M / driver 535.274.02.
- v0.0.3 passed offline tests of bounded preview extraction, actual MIME tools, mocked icon extraction, mocked installation/GE downloads, plugin migration, integrity, restore and uninstall.
- Full real SketchUp import/launch, real GE/VC downloads, icon extraction from the actual EXE, actual SKP/SKB files in Nemo, clean-OS/other-device testing and third-party plugin compatibility remain unverified for this release.
- Legacy v0.0.1 archives retain 125 known broken Proton11 links; the tested original restore still worked. Other Wine user/profile paths or activation can require manual changes after migration.
- This is not a native Linux SketchUp port or a replacement for a supported Windows license.

Keep your private bundles, archives, model files, plugin collections and account data off GitHub. Unofficial project by dv0, not affiliated with Trimble or Valve.
