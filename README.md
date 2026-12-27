# dv0-sketchup-linux

Experimental backup and restore utilities for SketchUp
2023 running on Linux through GE-Proton.

Author: dv0
Version: v0.0.1

## Features

- Backup of an existing SketchUp installation.
- SHA256 archive integrity verification.
- Restore into a separate directory.
- Automatic Proton symbolic link relocation.
- Standalone SketchUp launcher generation.

## Requirements

- Linux with Bash and Python 3.
- Installed Steam client and required runtime libraries.
- Existing working SketchUp 2023 installation.
- GE-Proton9-27.
- Sufficient free disk space.

## Usage

Close SketchUp, Wine, and Steam before proceeding.

### Backup

    ./backup.sh

Default backup directory:

    ~/dv0-backups/

### Restore

    ./restore.sh /path/to/backup.tar.gz

Default restore directory:

    ~/dv0-sketchup-restored/

The destination must not already exist.

### Launch

    ~/dv0-sketchup-restored/sketchup2023

## Tested Environment

- Linux Mint 22.2 Cinnamon (X11)
- Intel Core i7-4510U
- NVIDIA GeForce 840M
- NVIDIA driver 535.274.02
- SketchUp 2023
- GE-Proton9-27

## Test Results

- Backup and checksum verification: PASS
- Automatic restore: PASS
- Symbolic link relocation: PASS
- Functional testing: 10/10 PASS

Tested on the same computer as the original installation.

## Known Limitations

- Requires an existing Steam client.
- 125 unresolved legacy Proton11 symbolic links.
- Restored desktop integration is not automated.
- Cross-device and clean OS restore remain untested.
- Clean installation is not yet supported.

## Privacy and Licensing

This repository contains utility scripts only.
SketchUp and Proton binaries are not distributed here.

Keep backup archives private. They may contain
proprietary files, account data, and personal settings.

A valid SketchUp license is required.

This is an unofficial experimental project and is
not affiliated with Trimble or Valve.
