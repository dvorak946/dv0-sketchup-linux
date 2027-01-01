#!/usr/bin/env python3

# dv0-sketchup-linux
# Author: dv0
# Version: v0.0.1
# Proton symbolic link relocation utility

import os
import sys
from pathlib import Path

if len(sys.argv) != 3:
    sys.exit("Usage: relocate-prefix.py <prefix> <proton-directory>")

prefix = Path(sys.argv[1]).resolve()
proton = Path(sys.argv[2]).resolve()

if not prefix.is_dir():
    sys.exit("ERROR: Prefix not found.")

if not (proton / "proton").is_file():
    sys.exit("ERROR: Proton runtime not found.")

updated = 0
unchanged = 0
missing = 0
legacy = 0

for link in prefix.rglob("*"):
    if not link.is_symlink():
        continue

    target = link.readlink()

    # Resolve relative links lexically, without following links outside the prefix.
    effective = target if target.is_absolute() else Path(os.path.normpath(link.parent / target))

    marker = "/compatibilitytools.d/GE-Proton9-27/"

    if marker not in str(effective):
        if "/compatibilitytools.d/GE-Proton11-" in str(effective):
            legacy += 1
        continue

    relative_target = str(effective).split(marker, 1)[1]
    if Path(relative_target).is_absolute() or ".." in Path(relative_target).parts:
        print("UNSAFE Proton target:", target)
        missing += 1
        continue
    new_target = proton / relative_target

    if not new_target.exists():
        print("MISSING:", new_target)
        missing += 1
        continue

    if effective == new_target:
        unchanged += 1
        continue

    relative = os.path.relpath(new_target, link.parent)

    temporary = link.with_name(link.name + ".dv0-relocate")
    temporary.symlink_to(relative)
    os.replace(temporary, link)

    updated += 1

print("=== RELOCATION SUMMARY ===")
print("Updated:", updated)
print("Already correct:", unchanged)
print("Missing targets:", missing)
print("Legacy Proton11 links:", legacy)

if missing:
    sys.exit(1)
