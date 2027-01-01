# v0.0.3 testing and audit

Run on Linux as a regular user with Bash, Python 3.11+, Pillow, GNU coreutils, xdg-utils, shared-mime-info and desktop-file-utils.

```bash
bash tests/run-all.sh
```

## Verified by automated tests

- Bash syntax and Python compilation.
- Private bundle export, manifest verification, plugin-local settings and RBZ copying using dummy files.
- Rejection of modified manifests, existing destinations, plugin file collisions and symlinks/obvious credential files in plugin export.
- Simulated GE download with SHA512 verification, rejection of a changed archive and temporary download cleanup.
- Simulated prefix creation, VC++ setup, model path conversion and archive round trip from an imported layout using a fake Proton executable.
- v0.0.1-style archive import and old-username Proton symlink relocation; no replacement of original source installation.
- Archive inspections: wrong checksum, tampering, traversal, absolute paths, unsafe hardlinks, symlink ancestors, unsupported entry types and legitimate Wine Z: symlink.
- Nine thumbnail tests: synthetic SKP/SKB headers with PNG preview, uppercase extensions, absent/late preview, CRC mismatch, truncation, invalid model header, oversized dimensions, output/input collision and a 2 GiB sparse synthetic model.
- Actual desktop-file validation, XDG MIME registration and default selection in an isolated test HOME, including filenames with spaces and uppercase SKB.
- Icon conversion from mock wrestool output with generated ICO at multiple resolutions; installed thumbnailer execution for both extensions.
- Idempotent desktop installation; uninstall preserves previous default and locally modified files; simulated Trash cancellation/confirmation without touching original prefix or external model.

## Audit fixes

- Corrected the download checksum failure path: Bash conditional subshells can suppress errexit; now each failed checksum or extraction returns an error explicitly.
- Check and reject archive paths/files that can escape the extraction directory.
- Bound PNG scan, chunk count, preview memory and dimensions. Refuse invalid input; never write to the input file.
- Private export/backup files use restrictive permissions and unique destinations. Integrity checks are not a proof of authenticity; use trusted archives only.
- No blind overwrite of plugin files, desktop integration or existing installations; remove only managed unchanged files.
- Require confirmation before moving a marked installation to Trash; no permanent deletion fallback.

## Required manual tests before calling it stable

- Actual APT and Steam initial setup; GE/VC++ download and fresh prefix on real Linux Mint.
- Import and full backup restore with real SketchUp 2023 on a newly installed OS, normal activation and modeling/save/export.
- Native icon extraction from the actual SketchUp executable and display in Cinnamon.
- Real user SKP and SKB files (not just synthetic fixtures) with embedded previews; double-click SKP and Nemo thumbnail display.
- Test trusted plugins, including external/native dependencies and normal license activation.
- Restore on another device/GPU/user profile, and confirm file paths and project safety.

v0.0.1 was previously verified on the original computer, not on a clean OS. No claim of real v0.0.3 functional testing is made.
