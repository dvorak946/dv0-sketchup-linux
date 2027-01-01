# Reinstalling SketchUp 2023 on Linux Mint

Author: dv0

## Status

The v0.0.1 backup/restore workflow passed functional testing on the original computer. A fresh GE-Proton9-27 prefix and Microsoft Visual C++ x64 runtime were also successfully created. Installation of SketchUp from its official installer, native UCRT acquisition without Windows, and testing on a freshly installed OS remain unfinished. This is not a completed clean installer.

## Recommended recovery method

Before formatting Linux, close SketchUp and Steam, run `bash backup.sh`, and copy the resulting archive AND its `.sha256` file to external storage. Keep them private: they may contain proprietary binaries and account information. Verify the checksum from the archive directory using `sha256sum -c <archive-name>.sha256`.

On Linux Mint 22.2 Cinnamon, install the appropriate GPU driver using Driver Manager and reboot if required. The following dependency setup is proposed, not yet tested on a clean OS:

```bash
sudo apt update
sudo apt install git python3 steam-installer mesa-utils desktop-file-utils shared-mime-info python3-pil icoutils wget
```

Start Steam once to complete setup, then close it. Clone the tested release:

```bash
git clone --branch v0.0.1 https://github.com/dvorak946/dv0-sketchup-linux.git
cd dv0-sketchup-linux
bash restore.sh /path/to/your-backup.tar.gz
```

Keep the checksum beside the archive. The default restore destination must not already exist. Launch with:

```bash
"$HOME/dv0-sketchup-restored/sketchup2023"
```

The archive contains GE-Proton9-27; no separate download is required for this recovery route. Desktop integration is not restored automatically. Activation may be required. There are 125 known unresolved legacy Proton11 links. Clean OS and cross-device recovery are not yet validated.

## Experimental fresh installation (without backup)

Tested prerequisites: existing native Steam installation, GE-Proton9-27 installed under `~/.steam/debian-installation/compatibilitytools.d/GE-Proton9-27`, and sufficient disk space. On a fresh OS these prerequisites must first be installed. Obtain GE-Proton9-27 from https://github.com/GloriousEggroll/proton-ge-custom/releases/tag/GE-Proton9-27 and extract into Steam's compatibilitytools.d directory if needed.

Close Steam and SketchUp. Use a separate prefix; never point these commands at your working installation. Run in the same terminal:

```bash
export STEAM_ROOT="$HOME/.steam/debian-installation"
export CLEAN_ROOT="$HOME/dv0-sketchup-clean"
export PROTON="$STEAM_ROOT/compatibilitytools.d/GE-Proton9-27/proton"
export STEAM_COMPAT_CLIENT_INSTALL_PATH="$STEAM_ROOT"
export STEAM_COMPAT_DATA_PATH="$CLEAN_ROOT/compatdata"
mkdir -p "$CLEAN_ROOT"/{compatdata,installers,logs}
```

Check that `$PROTON` exists and that `$STEAM_COMPAT_DATA_PATH/pfx` does not already exist before initializing:

```bash
"$PROTON" run wineboot.exe -u
wget -O "$CLEAN_ROOT/installers/vc_redist.x64.exe" https://aka.ms/vs/17/release/vc_redist.x64.exe
"$PROTON" run "$CLEAN_ROOT/installers/vc_redist.x64.exe"
```

Accept Microsoft's license and complete installation. Verify `mfc140u.dll`, `msvcp140.dll`, `vcruntime140.dll` and `vcruntime140_1.dll` in `pfx/drive_c/windows/system32`. The tested fresh prefix was 669 MB before runtime installation and 688 MB afterward. The Microsoft URL may serve newer versions over time.

### Remaining experimental steps (not validated)

Obtain a legitimate SketchUp 2023 Windows installer. Candidate historical offline URL (availability not verified): https://download.sketchup.com/SketchUpStudioFull-2023-1-340-117.exe . If available, verify provenance and signature before running. A valid license is required. Running the official installer in this prefix has not yet been tested.

The previously working installation used `PROTON_USE_WINED3D=1` and `WINEDLLOVERRIDES="mfh264enc=;ucrtbase=n,b"`, with a native Windows x64 `ucrtbase.dll` placed beside SketchUp.exe. The native DLL was obtained from the user's Windows installation; a legitimate independent source and reproducible setup are still unresolved. The fresh prefix's Wine UCRT is not confirmed equivalent. Do not download random DLLs or assume the overrides alone solve the problem.

After installation and runtime troubleshooting, test launch, modeling, opening/saving SKP, materials/components/styles, image export and stability. Desktop launcher, file associations and thumbnails are future automation tasks. No proprietary binaries or private backup archives are distributed by this repository.
