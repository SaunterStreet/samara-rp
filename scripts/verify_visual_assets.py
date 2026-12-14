#!/usr/bin/env python3
"""Offline geometry/integration invariants; engine and visual QA are recorded separately."""
import base64
import hashlib
import json
from pathlib import Path
import struct
import re
import xml.etree.ElementTree as ET
ROOT=Path(__file__).resolve().parent.parent
manifest=json.loads((ROOT/'assets/exports/manifest.json').read_text())
assert len({a['name'] for a in manifest['assets']}) == len(manifest['assets'])
assert {'SamaraRailStation', 'SoyuzMuseum', 'KuibyshevOpera'} <= {a['name'] for a in manifest['assets']}
triangles=0
for asset in manifest['assets']:
    name=asset['name'];packed=ROOT/f'assets/exports/{name}.mesh.json'
    assert hashlib.sha256(packed.read_bytes()).hexdigest()==asset['geometrySha256'],name
    records=json.loads(packed.read_text());assert len(records)==asset['meshParts']
    total=0
    for index,r in enumerate(records,1):
        v,n,f=(base64.b64decode(r[k],validate=True)for k in ('Vertices','Normals','Faces'))
        assert len(v)==r['VertexCount']*6 and len(n)==r['NormalCount']*6 and len(f)==r['FaceCount']*13
        assert r['FaceCount']<=5000
        for face in struct.iter_unpack('<HHHHHHB',f):
            assert max(face[:3])<r['VertexCount'] and max(face[3:6])<r['NormalCount'] and face[6]<len(r['Palette'])
        if 'Texture' in r:
            uv,face_uv=(base64.b64decode(r[k],validate=True) for k in ('UVs','FaceUVs'))
            assert len(uv)==r['UVCount']*(8 if r.get('UVEncoding')=='Float32' else 4) and len(face_uv)==r['FaceCount']*6,name
            assert all(max(ids)<r['UVCount'] for ids in struct.iter_unpack('<HHH',face_uv)),name
            assert (ROOT/f"src/server/world/textures/{r['Texture']}.luau").exists(),name
        assert (ROOT/f'src/server/world/meshes/{name}/init.luau').exists()
        total+=r['FaceCount']
    assert total==asset['triangles'];triangles+=total
    assert (ROOT/f'assets/exports/{name}.glb').read_bytes()[:4]==b'glTF'
assert (ROOT/'assets/blender/SamaraLibrary.blend').stat().st_size>100000
for path in (ROOT/'assets/textures').glob('*.texture.json'):
    texture=json.loads(path.read_text())
    png=path.with_name(texture['Name']+'.png').read_bytes()
    assert hashlib.sha256(png).hexdigest()==texture['PngSha256']
    assert png[:8]==b'\x89PNG\r\n\x1a\n'
    assert struct.unpack('>II',png[16:24])==(texture['Width'],texture['Height'])
    assert 0<texture['Width']<=1024 and 0<texture['Height']<=1024
    compressed=base64.b64decode(texture['Pixels'],validate=True)
    assert compressed[:4]==bytes.fromhex('28b52ffd'),'Expected a standard Zstandard frame'
    # Roblox rejects streaming frames without a known decoded size. Parse the
    # standard frame header even on CI hosts without the optional authoring CLI.
    flag=compressed[4];single=bool(flag&32);fcs_flag=flag>>6
    offset=5+(0 if single else 1)+(0,1,2,4)[flag&3]
    count=(1 if single else 0,2,4,8)[fcs_flag]
    assert count,'Zstd frame must include decompressed size'
    decoded_size=int.from_bytes(compressed[offset:offset+count],'little')+(256 if fcs_flag==1 else 0)
    assert decoded_size==texture['Width']*texture['Height']*4
print(f"PASS: {len(manifest['assets'])} original Blender assets, {triangles} triangles in library, packed geometry and GLBs valid")

# Uploaded runtime templates replace byte-for-byte checks of archived Luau chunks.
ids=json.loads((ROOT/'assets/asset-ids.json').read_text())
xml=ET.parse(ROOT/'assets/uploaded-mesh-templates.rbxmx')
parts={i.findtext("Properties/string[@name='Name']"):i for i in xml.findall(".//Item[@class='MeshPart']")}
expected={p['Name']:p for a in ids['Assets'].values() for p in a['Parts']}
assert set(parts)==set(expected)
for name,row in expected.items():
    part=parts[name]
    assert re.fullmatch(r'rbxassetid://[1-9]\d*',row['MeshId'])
    assert re.fullmatch(r'rbxassetid://[1-9]\d*',row['TextureId'])
    assert part.findtext("Properties/Content[@name='MeshId']/url")==row['MeshId']
    assert part.findtext("Properties/Content[@name='TextureID']/url")==row['TextureId']
    for axis,size in zip('XYZ',row['Size']):
        assert abs(float(part.findtext(f"Properties/Vector3[@name='InitialSize']/{axis}"))-size*.28)<1e-6
assert all(re.fullmatch(r'rbxassetid://[1-9]\d*',v) for v in ids['PaintTextures'].values())
print(f"PASS: {len(parts)} uploaded MeshPart templates + static paint IDs; no Luau payload read")
