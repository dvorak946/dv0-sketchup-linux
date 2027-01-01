#!/usr/bin/env python3
import hashlib
import importlib.util
import io
from pathlib import Path
import tarfile
import tempfile
import unittest

script = Path(__file__).resolve().parents[1]/"scripts/archive.py"
spec=importlib.util.spec_from_file_location("archive",script)
m=importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)


class ArchiveTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.path=Path(self.tmp.name)/"backup.tar.gz"

    def tearDown(self):
        self.tmp.cleanup()

    def archive(self, entries):
        with tarfile.open(self.path, "w:gz") as t:
            for name, kind, target in entries:
                i=tarfile.TarInfo(name)
                if kind=="file":
                    i.size=1
                    t.addfile(i, io.BytesIO(b"x"))
                else:
                    i.type={"sym":tarfile.SYMTYPE, "hard":tarfile.LNKTYPE,"fifo":tarfile.FIFOTYPE}[kind]
                    i.linkname=target
                    t.addfile(i)
        Path(str(self.path)+".sha256").write_text(hashlib.sha256(self.path.read_bytes()).hexdigest()+"  "+self.path.name+"\n")

    def test_wine_symlink(self):
        self.archive([(".steam/pfx/dosdevices/z:", "sym", "/"),(".steam/pfx/drive_c/file", "file", "")])
        m.verify(self.path)
        self.assertEqual(m.inspect(self.path),1)

    def test_traversal(self):
        self.archive([(".steam/../../bad", "file","")])
        with self.assertRaises(ValueError):m.inspect(self.path)

    def test_absolute(self):
        self.archive([("/tmp/test","file","")])
        with self.assertRaises(ValueError):m.inspect(self.path)

    def test_symlink_parent(self):
        self.archive([(".steam/link","sym","/tmp"),(".steam/link/file","file","")])
        with self.assertRaises(ValueError):m.inspect(self.path)

    def test_hardlink_escape(self):
        self.archive([(".steam/file","hard","/etc/passwd")])
        with self.assertRaises(ValueError):m.inspect(self.path)

    def test_fifo(self):
        self.archive([(".steam/fifo","fifo","")])
        with self.assertRaises(ValueError):m.inspect(self.path)

    def test_invalid_checksum_target(self):
        self.archive([(".steam/file","file","")])
        Path(str(self.path)+".sha256").write_text("0"*64+"  other.tar.gz\n")
        with self.assertRaises(ValueError):m.verify(self.path)

    def test_tampering(self):
        self.archive([(".steam/file","file","")])
        with self.path.open("ab") as f:f.write(b"changed")
        with self.assertRaises(ValueError):m.verify(self.path)


if __name__=="__main__":
    unittest.main(verbosity=2)
