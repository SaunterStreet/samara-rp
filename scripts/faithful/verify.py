"""Blender background check of final flat FBX dependencies, geometry and Studio-space OBBs."""
import json, sys
from pathlib import Path
import numpy as np
R=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(R/'scripts'))
sys.path.insert(0,str(Path(__file__).resolve().parent))
from budgets import budget
from audit_fbx_materials import inspect_fbx
import struct
def read(path):return json.loads(path.read_text())
d=R/'assets/import_ready/40_faithful'
manifest=read(d/'manifest.json')
assert set(manifest['assets'])=={f.stem for f in d.glob('*.fbx')}
assert sorted(manifest['files'])==sorted(p.name for p in d.iterdir() if p.name!='manifest.json')
maximum=0;alpha=0;largest=0
categories={r['asset']:r['category'] for r in read(R/'assets/sources/_pipeline/preimport-qa/catalog.json')}
for n in manifest['assets']:
    parts,dups=inspect_fbx(d/(n+'.fbx'),True);spec=read(d/(n+'.roblox-materials.json'))
    assert not dups and set(spec)==set(parts)
    assert not any(k.startswith('COL_') for k in parts)
    assert (R/'docs/images/faithful'/(n+'.jpg')).exists()
    count=0
    for key,p in parts.items():
        assert len(p['materials'])==1 and p['triangles']<=10000
        count+=p['triangles'];maximum=max(maximum,p['triangles']);m=spec[key]
        maps=p['materials'][0]['maps']
        if 'colorMap' in m:assert m['colorMap'] in maps.get('DiffuseColor',[]),(n,key,m,maps)
        for files in maps.values():
            for f in files:
                assert f and (d/f).is_file(),(n,key,f)
        for k in ('colorMap','normalMap','metalnessMap','roughnessMap'):
            if k in m:
                with (d/m[k]).open('rb') as f:size=struct.unpack('>II',f.read(24)[16:24])
                assert max(size)<=1024
        alpha+=m['alpha']
    assert count<= budget(n,categories.get(n,'transport'))
    assert count==manifest['measurements'][n]['triangles'],(n,count,manifest['measurements'][n])
    largest=max(largest,count)
    for box in read(d/(n+'.collision.json'))['boxes'].values():
        rot=np.array(box['rotation']).reshape(3,3)
        assert min(box['size'])>=0 and np.isfinite(box['center']).all() and abs(np.linalg.det(rot)-1)<.001
    assert (d/(n+'.license.txt')).stat().st_size>0
print('FAITHFUL VERIFIED',len(manifest['assets']),'FBX; max mesh',maximum,'max model',largest,'alpha materials',alpha)
