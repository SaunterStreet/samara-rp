"""Offline invariants for the upload package; no Blender/Studio/Pillow required."""
import json
import struct
import unittest
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent

class MeshImportPackage(unittest.TestCase):
    def test_geometry_and_pivots(self):
        manifest = json.loads((ROOT/'assets/asset-ids.json').read_text())
        source = json.loads((ROOT/'assets/exports/manifest.json').read_text())
        self.assertEqual(set(manifest['Assets']), {a['name'] for a in source['assets']})
        for name, asset in manifest['Assets'].items():
            raw = (ROOT/'assets/import-package'/f'{name}.glb').read_bytes()
            magic, version, length = struct.unpack_from('<4sII', raw)
            self.assertEqual((magic, version, length), (b'glTF', 2, len(raw)))
            size, kind = struct.unpack_from('<I4s', raw, 12)
            self.assertEqual(kind, b'JSON')
            doc = json.loads(raw[20:20+size])
            self.assertEqual(len(doc['nodes']), len(asset['Parts']))
            for node, row in zip(doc['nodes'], asset['Parts']):
                self.assertEqual(node['name'], row['Name'])
                self.assertEqual(node['translation'], [n*.28 for n in row['Center']])
                primitive = doc['meshes'][node['mesh']]['primitives'][0]
                count = doc['accessors'][primitive['attributes']['POSITION']]['count']
                self.assertEqual(count, row['Triangles']*3)
                self.assertLessEqual(count, 15000)
                self.assertTrue(all(n > 0 for n in row['Size']))
            for view in doc['bufferViews']:
                self.assertEqual(view['byteOffset'] % 4, 0)
                self.assertLessEqual(view['byteOffset']+view['byteLength'], doc['buffers'][0]['byteLength'])

if __name__ == '__main__':
    unittest.main()
