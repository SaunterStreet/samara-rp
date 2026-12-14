import json
import struct
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import gate
from inventory import digest, fbx


class ImportTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.pkg = self.root / "package"
        self.pkg.mkdir()
        manifest = self.root / "review.json"
        self.allowed = b"approved fixture bytes"
        manifest.write_text(json.dumps({"images": {digest(self.allowed): {"status": "проверено"}, digest(b"rejected"): {"status": "отклонено"}}}))
        (self.root / "remote.json").write_text("{}")
        m = patch.object(gate, "MANIFEST", manifest)
        m.start()
        self.addCleanup(m.stop)

    def test_replacement_and_rename(self):
        p = self.pkg / "image.png"
        p.write_bytes(self.allowed)
        self.assertEqual(gate.check_paths([self.pkg]), 1)
        p.write_bytes(b"rejected")
        with self.assertRaises(ValueError):
            gate.promote(self.pkg, self.root / "delivery")
        self.assertFalse((self.root / "delivery").exists())
        p.rename(self.pkg / "other.jpg")
        with self.assertRaises(ValueError):
            gate.check_paths([self.pkg])

    def test_existing_unreviewed_file_blocks_merged_delivery(self):
        dest = self.root / "delivery"
        dest.mkdir()
        (dest / "old.png").write_bytes(b"unreviewed")
        (self.pkg / "checked.png").write_bytes(self.allowed)
        with self.assertRaises(ValueError):
            gate.promote(self.pkg, dest)
        self.assertFalse((dest / "checked.png").exists())
        (self.pkg / "old.png").write_bytes(self.allowed)
        gate.promote(self.pkg, dest)
        self.assertEqual((dest / "old.png").read_bytes(), self.allowed)

    def test_broken_sidecars_unknown_cloud_and_malformed_containers(self):
        cases = {"m.roblox-materials.json": '{"F_08_00":{"colorMap":"missing.png"}}',
                 "a.rbxmx": '<roblox><Item class="MeshPart"><Properties><Content name="TextureContent"><uri>rbxassetid://42</uri></Content></Properties></Item></roblox>',
                 "broken.fbx": "broken", "raw.zip": "archive"}
        for filename, content in cases.items():
            p = self.pkg / filename
            p.write_text(content)
            with self.subTest(filename), self.assertRaises(ValueError):
                gate.check_paths([p])

    def test_embedded_glb(self):
        doc = json.dumps({"images": [{"bufferView": 0}], "bufferViews": [{"buffer": 0, "byteLength": 4}]}).encode()
        chunk = struct.pack("<I4s", len(doc), b"JSON") + doc + struct.pack("<I4s", 4, b"BIN\x00") + b"evil"
        p = self.pkg / "embedded.glb"
        p.write_bytes(struct.pack("<4sII", b"glTF", 2, 12 + len(chunk)) + chunk)
        with self.assertRaisesRegex(ValueError, "embedded.glb#0"):
            gate.check_paths([p])

    def test_embedded_fbx(self):
        def node(name, props=b"", count=0, children=()):
            return fbx.Node(name, count, props, list(children), bool(children))
        raw = node(b"Content", b"R"+struct.pack("<I", 4)+b"evil", 1)
        video = node(b"Video", b"L"+struct.pack("<q", 37), 1, [raw])
        root = node(b"", children=[node(b"Objects", children=[video]), node(b"Connections")])
        p = self.pkg / "embedded.fbx"
        fbx.write(p, root, 7400, bytes(20)+struct.pack("<I", 7400)+bytes(136))
        with self.assertRaisesRegex(ValueError, "embedded.fbx#37"):
            gate.check_paths([p])
