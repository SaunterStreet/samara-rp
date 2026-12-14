"""Verify portable texture and room budgets and R15 access to every interaction."""
from pathlib import Path
import json,math,struct
import xml.etree.ElementTree as ET
from collections import deque
ROOT=Path(__file__).resolve().parents[2]
D=ROOT/'assets/import_ready/30_interiors'
def read(p):return json.loads(p.read_text())
def name(item):return item.findtext("Properties/string[@name='Name']")
manifest=read(D/'manifest.json')
native=ET.parse(ROOT/'assets/interiors/templates.rbxmx').getroot().find('Item')
assert len(manifest)==6
assert set(manifest).issubset({name(model) for model in native.findall('Item')})
for model in native.findall('Item'):
    id=name(model)
    if id not in manifest:continue
    r=manifest[id];markers=read(D/(id+'.markers.json'));boxes=read(D/(id+'.collision.json'))['boxes'];materials=read(D/(id+'.roblox-materials.json'))
    parts={name(o):o for o in model.findall("Item[@class='Part']")}
    assert model.findtext("Properties/Ref[@name='PrimaryPart']")==parts['Origin'].attrib['referent']
    assert all(n in parts for n in markers)
    assert (D/(id+'.fbx')).is_file() and r['triangles']<=40000 and len(materials)==r['parts']
    for m in materials.values():
        if 'colorMap' in m:
            with (D/m['colorMap']).open('rb') as f:w,h=struct.unpack('>II',f.read(24)[16:24])
            assert max(w,h)<=1024
    for view in ('wide','eye'):assert (ROOT/'docs/images/interiors'/(id+'-'+view+'.png')).stat().st_size>20000
    floor=next(v for k,v in boxes.items() if k.startswith('Floor_'));w,_,d=floor['size']
    # Conservative square around the avatar torso; test points in half-stud increments.
    step=.5;radius=.85
    obstacles=[]
    for b in boxes.values():
        if b['center'][1]-b['size'][1]/2>=5.5 or b['center'][1]+b['size'][1]/2<=.15:continue
        assert b['rotation']==[1,0,0,0,1,0,0,0,1],id
        x,_,z=b['center'];dx,_,dz=b['size'];obstacles.append((x-dx/2-radius,x+dx/2+radius,z-dz/2-radius,z+dz/2+radius))
    def free(x,z):
        return abs(x)<w/2-radius and abs(z)<d/2-radius and not any(a<x<b and c<z<e for a,b,c,e in obstacles)
    def cell(p):return round(p[0]/step),round(p[2]/step)
    start=cell(markers['SpawnIn']['position']);queue=deque([start]);seen=set()
    while queue:
        a,b=queue.popleft()
        if (a,b) in seen or not free(a*step,b*step):continue
        seen.add((a,b));queue.extend(((a-1,b),(a+1,b),(a,b-1),(a,b+1)))
    for n,v in markers.items():
        a,b=cell(v['position'])
        # Prompts are usable within nine studs; require reachable standing space
        # within 1.5 studs of each authored service or exit marker.
        assert any((a+i,b+j) in seen for i in range(-3,4) for j in range(-3,4) if i*i+j*j<=9),(id,n,v)
    print(id,r['triangles'],'tri,',r['parts'],'meshes,',len(seen),'reachable R15 cells')
