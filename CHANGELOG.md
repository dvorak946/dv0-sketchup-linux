# Changelog

## v0.0.3 - 2027-01-01

Experimental Desktop Integration & Migration pre-release.

- Added XDG SKP file association, SKP/SKB thumbnail registration and standalone bounded PNG preview extraction.
- Added optional icon extraction, multiple icon resolutions and safe desktop uninstall.
- Added private plugin export/import, optional RBZ collection and SHA256 bundle manifests.
- Extended private full backup to imported and restored installations while retaining v0.0.1 canonical archive format.
- Added archive preflight validation, disk-space checks and optional confirmed Trash removal.
- Fixed SHA512 failure handling in the GE-Proton download path.
- Added offline regression, archive safety, thumbnail, fake-download and desktop integration tests.

All offline tests passed. Real SketchUp, real SKP/SKB in Nemo, actual binary downloads, clean OS and cross-device testing remain outstanding.

## v0.0.2 - 2027-01-01

Experimental automated environment installer.

- APT dependency setup, pinned GE-Proton download, fresh prefix and VC++ setup, private import bundle, isolated restore, and optional menu shortcut.
- Offline mock export/import/restore/relocation/launcher tests passed.

## v0.0.1 - 2026-12-27

Initial private backup and restore utility. Real backup/restore, relocation of 24 links and 10/10 functional tests passed on the original machine. 125 unresolved legacy Proton11 links; cross-device restore not verified.
