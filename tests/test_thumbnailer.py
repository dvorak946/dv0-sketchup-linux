#!/usr/bin/env python3
import importlib.util
import io
from pathlib import Path
import struct
import tempfile
import unittest
import zlib
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("thumbnailer", ROOT/"scripts/skp-thumbnailer.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)


class ThumbnailTests(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        self.root = Path(self.t.name)
        self.header = b"\xff\xfe" + "SketchUp Model".encode("utf-16-le")
        self.header = self.header.ljust(148, b"\0")
        image = Image.new("RGB", (320, 160), "green")
        b = io.BytesIO()
        image.save(b, format="PNG")
        self.png = b.getvalue()

    def tearDown(self):
        self.t.cleanup()

    def sample(self, data, ext=".skp"):
        p = self.root/("model "+ext)
        p.write_bytes(data)
        return p

    def output(self):
        return self.root/"thumbnail.png"

    def test_skp_skb(self):
        for ext in (".skp", ".skb", ".SKP", ".SKB"):
            with self.subTest(ext=ext):
                m.thumbnail(self.sample(self.header+self.png, ext), self.output(), 128)
                with Image.open(self.output()) as image:
                    self.assertEqual(image.size, (128,64))
                    self.assertEqual(image.getpixel((0,0)), (0,128,0,255))

    def test_large_model_sparse(self):
        src = self.sample(self.header+self.png)
        with src.open("ab") as f:
            f.truncate(2*1024**3)
        m.thumbnail(src, self.output(), 64)
        with Image.open(self.output()) as image:
            self.assertEqual(image.size, (64,32))

    def test_bad_signature(self):
        with self.assertRaises(ValueError):
            m.thumbnail(self.sample(b"not a model"+self.png), self.output(), 128)

    def test_no_preview(self):
        with self.assertRaises(ValueError):
            m.thumbnail(self.sample(self.header), self.output(), 128)

    def test_truncated(self):
        with self.assertRaises(ValueError):
            m.thumbnail(self.sample(self.header+self.png[:-8]), self.output(), 128)

    def test_bad_crc(self):
        png = bytearray(self.png)
        png[-1] ^= 1
        with self.assertRaises(ValueError):
            m.thumbnail(self.sample(self.header+png), self.output(), 128)
        self.assertFalse(self.output().exists())

    def test_oversized(self):
        data = struct.pack(">IIBBBBB", 1000000, 1000000, 8, 2, 0, 0, 0)
        chunk = b"IHDR"+data
        png = m.PNG+struct.pack(">I", len(data))+chunk+struct.pack(">I", zlib.crc32(chunk))
        with self.assertRaises(ValueError):
            m.thumbnail(self.sample(self.header+png), self.output(), 128)

    def test_output_equals_input(self):
        p = self.sample(self.header+self.png)
        with self.assertRaises(ValueError):
            m.thumbnail(p, p, 32)
        self.assertEqual(p.read_bytes(), self.header+self.png)

    def test_late_png(self):
        with self.assertRaises(ValueError):
            m.thumbnail(self.sample(self.header+b"\0"*65536+self.png), self.output(), 128)


if __name__ == "__main__":
    unittest.main(verbosity=2)
