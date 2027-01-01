#!/usr/bin/env python3
"""Extract a bounded, embedded PNG preview from a SketchUp model or backup."""
import argparse
import io
import os
from pathlib import Path
import struct
import sys
import tempfile
import zlib

from PIL import Image

PNG = b"\x89PNG\r\n\x1a\n"
HEADER_LIMIT = 256
SCAN_LIMIT = 64 * 1024
MAX_PNG = 32 * 1024 * 1024
MAX_PIXELS = 16_000_000
MAX_SIDE = 8192
Image.MAX_IMAGE_PIXELS = MAX_PIXELS


def model_header(data):
    return (b"SketchUp Model" in data[:HEADER_LIMIT] or
            "SketchUp Model".encode("utf-16-le") in data[:HEADER_LIMIT] or
            "SketchUp Model".encode("utf-16-be") in data[:HEADER_LIMIT])


def extract_png(stream, offset):
    stream.seek(offset)
    if stream.read(8) != PNG:
        raise ValueError("bad PNG signature")
    result = bytearray(PNG)
    chunks = 0
    while len(result) < MAX_PNG and chunks < 8192:
        header = stream.read(8)
        if len(header) != 8:
            raise ValueError("truncated PNG")
        count, kind = struct.unpack(">I4s", header)
        if count > MAX_PNG - len(result) - 12:
            raise ValueError("preview exceeds limit")
        payload = stream.read(count)
        crc = stream.read(4)
        if len(payload) != count or len(crc) != 4:
            raise ValueError("truncated PNG chunk")
        if zlib.crc32(kind + payload) & 0xFFFFFFFF != struct.unpack(">I", crc)[0]:
            raise ValueError("bad PNG CRC")
        if chunks == 0:
            if kind != b"IHDR" or count != 13:
                raise ValueError("invalid PNG header")
            w, h = struct.unpack(">II", payload[:8])
            if not (0 < w <= MAX_SIDE and 0 < h <= MAX_SIDE and w*h <= MAX_PIXELS):
                raise ValueError("preview dimensions exceed limit")
        result.extend(header + payload + crc)
        chunks += 1
        if kind == b"IEND":
            if count:
                raise ValueError("invalid end chunk")
            return bytes(result)
    raise ValueError("PNG end not found")


def thumbnail(source, output, size):
    if source.suffix.lower() not in {".skp", ".skb"} or not source.is_file():
        raise ValueError("not an SKP/SKB file")
    if not 1 <= size <= 1024:
        raise ValueError("thumbnail size must be 1..1024")
    if source.resolve() == output.resolve():
        raise ValueError("output must not be input")
    with source.open("rb") as stream:
        head = stream.read(SCAN_LIMIT + len(PNG))
        if not model_header(head):
            raise ValueError("unrecognized SketchUp header")
        offset = head.find(PNG)
        # Avoid decoding arbitrary textures later in the model; only inspect the initial preview.
        if offset < 0 or offset >= SCAN_LIMIT:
            raise ValueError("no embedded PNG preview")
        png = extract_png(stream, offset)
    with Image.open(io.BytesIO(png)) as image:
        if image.format != "PNG":
            raise ValueError("unexpected preview format")
        image.verify()
    with Image.open(io.BytesIO(png)) as image:
        image = image.convert("RGBA")
        image.thumbnail((size, size), Image.Resampling.LANCZOS)
        # Save atomically; don't pass any source metadata to the thumbnail.
        with tempfile.NamedTemporaryFile(dir=output.parent, prefix=".dv0-thumb-", delete=False) as f:
            tmp = Path(f.name)
            try:
                image.save(f, format="PNG")
                f.close()
                os.replace(tmp, output)
            finally:
                tmp.unlink(missing_ok=True)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("input", type=Path)
    p.add_argument("output", type=Path)
    p.add_argument("size", type=int)
    args = p.parse_args()
    try:
        thumbnail(args.input, args.output, args.size)
    except (OSError, ValueError, SyntaxError, Image.DecompressionBombError) as exc:
        print(f"dv0 thumbnailer: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
