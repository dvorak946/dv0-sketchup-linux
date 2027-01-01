# Changelog

## v0.0.2 - 2027-01-01

Experimental automated environment installer.

- Added APT dependency installation and pinned GE-Proton download with SHA512 verification.
- Added private bundle export and fresh-prefix import with VC++ runtime installation.
- Added a per-user desktop menu entry helper.
- Preserved the v0.0.1 archive format and restore workflow.
- Fixed restored launcher handling of relative SKP paths and custom Steam roots.
- Added offline smoke tests with fake Proton and dummy files.

Bash syntax and offline smoke tests passed. Actual APT installation, upstream downloads and full fresh import on Linux Mint remain unverified. This release is intended as a prerelease.

## v0.0.1 - 2026-12-27

Initial experimental backup and restore release.

- Backup utility, SHA256 verification, isolated restore, automatic Proton link relocation and standalone launcher.
- Real backup/restore, relocation of 24 links and 10/10 functional tests passed on the original machine.
- 125 unresolved legacy Proton11 links; cross-device restore not verified.
