# Reinstall checklist

## Before formatting Linux Mint

1. Close SketchUp, Wine and Steam.
2. Preserve your original v0.0.1 backup archive and its matching .sha256 file on external storage. If making a new archive of the **original** Steam installation, use `bash backup.sh /path/to/external-drive`.
3. Optionally export a smaller private import bundle: `bash export-bundle.sh "/path/to/external-drive/SketchUp-bundle"`.
4. Back up your own SKP models and extensions separately. Do not store the only copy on the system partition you intend to format.

If a manual bundle is needed, copy the following from an installation you own and are permitted to use:

```text
SketchUp-bundle/
  SketchUp 2023/
    SketchUp.exe
    ucrtbase.dll
    ...all remaining program files and subdirectories...
  Assets/
    Materials/
    Components/
    Styles/
```

The program files are from `C:\Program Files\SketchUp\SketchUp 2023`. The asset folders are from `C:\ProgramData\SketchUp\SketchUp 2023\SketchUp`. The previously working native x64 UCRT was copied from the user's Windows 10 System32 directory into the program folder. Use your own known working native copy, not a random DLL download or the Wine builtin. Do not copy Windows or SketchUp account/license data as a workaround.

## After installing Linux Mint

1. Install the appropriate graphics driver via Driver Manager, reboot, and check OpenGL with `glxinfo -B` (after dependencies are installed).
2. Clone this repository or download the corresponding release source archive.
3. Run `bash install.sh --restore "/path/to/backup.tar.gz"` (recommended) or `bash install.sh --import "/path/to/SketchUp-bundle"` (experimental). These install system packages. If Steam has not completed its initial setup, open Steam manually, exit it, then rerun the command. `--skip-apt` is available after successful package installation.
4. Launch with `~/dv0-sketchup-restored/sketchup2023` or `~/dv0-sketchup-installed/sketchup2023`. Sign in/activate normally if required.
5. Verify welcome screen, modeling, opening/saving SKP, materials/components/styles and image export before relying on the installation.
6. Add a desktop menu entry using `bash desktop.sh /path/to/sketchup2023`.

Use `--dest "/another/new/directory"` to choose a separate destination. It must not already exist. Allow at least several GB for the new prefix, files and temporary downloads; actual space depends on the packages and installation. On an interrupted import, keep the logs, inspect the partial destination and choose a new destination for retry. The script does not delete existing installations.

## Dependencies

Automatic setup is intended for native Steam on Linux Mint x86-64, not Flatpak. GE-Proton9-27 is downloaded from its [upstream release](https://github.com/GloriousEggroll/proton-ge-custom/releases/tag/GE-Proton9-27). The fresh import uses the same Microsoft VC++ x64 download URL as the earlier tested setup; the binary served may change. A saved trusted installer can be supplied using `--vcredist FILE`.

The recommended archive restore does not require a new GE-Proton download. The fresh-copy route does not preserve all installer registry entries or licensing state. An official SketchUp installer workflow is not implemented.

## Status

The original v0.0.1 restore worked on the original computer. v0.0.2 passed offline tests using simulated files and a simulated Proton executable; a complete fresh Linux Mint installation has not yet been tested.

Do not upload the private bundle or backup to GitHub.
