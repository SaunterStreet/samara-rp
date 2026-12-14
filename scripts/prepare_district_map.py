"""Reproducible cropped/rotated road data. Geographic data is ODbL-1.0, see assets/references.

Use --extract path.osm once to select the source database extract. Normal runs are offline.
The compact map preserves actual junctions, street order and Leningradskaya's pedestrian zone.
"""
import json
import math
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parent.parent
REF=ROOT/'assets/references/samara-streets.geojson'
NAMES=('Ленинград','Некрасов','Куйбышев','Горького','Разина','Фрунзе','Чапаев','Галактионов','Льва Толстого','Венцека','площадь Революции')
ORIGIN=(50.08923,53.1879423)
AXIS=(-.922,.387)  # toward the Volga along Leningradskaya
SCALE=.65  # studs per geographic metre; intentional compact gameplay compression
BOUNDS=(-385,-332,385,354)

def project(lon,lat):
    east=(lon-ORIGIN[0])*111320*math.cos(math.radians(ORIGIN[1]));north=(lat-ORIGIN[1])*111320
    return (-80+(east*AXIS[1]-north*AXIS[0])*SCALE, -40-(east*AXIS[0]+north*AXIS[1])*SCALE)

def clip(a,b):
    dx,dz=b[0]-a[0],b[1]-a[1];lo,hi=0.,1.
    for p,q in ((-dx,a[0]-BOUNDS[0]),(dx,BOUNDS[2]-a[0]),(-dz,a[1]-BOUNDS[1]),(dz,BOUNDS[3]-a[1])):
        if abs(p)<1e-10:
            if q<0:return None
        else:
            r=q/p
            if p<0:lo=max(lo,r)
            else:hi=min(hi,r)
            if lo>hi:return None
    return [[round(a[0]+t*dx,2),round(a[1]+t*dz,2)]for t in (lo,hi)]

def simplify(points,tolerance=1.2):
    if len(points)<3:return points
    a,b=points[0],points[-1];dx,dz=b[0]-a[0],b[1]-a[1];den=math.hypot(dx,dz) or 1
    distances=[abs(dz*(x-a[0])-dx*(z-a[1]))/den for x,z in points]
    m=max(distances);i=distances.index(m)
    return simplify(points[:i+1],tolerance)[:-1]+simplify(points[i:],tolerance)if m>tolerance else [a,b]

if '--extract' in sys.argv:
    root=ET.parse(sys.argv[sys.argv.index('--extract')+1]).getroot()
    nodes={n.get('id'):[float(n.get('lon')),float(n.get('lat'))]for n in root.findall('node')}
    features=[]
    for way in root.findall('way'):
        tags={t.get('k'):t.get('v')for t in way.findall('tag')}
        if tags.get('highway')not in ('primary','secondary','tertiary','residential','pedestrian','primary_link','secondary_link','tertiary_link'):continue
        if not any(name in tags.get('name','')for name in NAMES):continue
        coords=[nodes[n.get('ref')]for n in way.findall('nd')if n.get('ref')in nodes]
        if not any(clip(project(*a),project(*b))for a,b in zip(coords,coords[1:])):continue
        features.append({'type':'Feature','properties':{'osm_way':way.get('id'),'name':tags['name'],'highway':tags['highway']},'geometry':{'type':'LineString','coordinates':coords}})
    REF.parent.mkdir(parents=True,exist_ok=True)
    REF.write_text(json.dumps({'type':'FeatureCollection','license':'ODbL-1.0','attribution':'© OpenStreetMap contributors','source':'https://api.openstreetmap.org/api/0.6/map?bbox=50.076,53.179,50.108,53.198','checked':'2026-10-25','features':features},ensure_ascii=False,indent=2))

data=json.loads(REF.read_text());roads=[]
for feature in data['features']:
    props=feature['properties'];points=simplify([project(*p)for p in feature['geometry']['coordinates']])
    path=[]
    for a,b in zip(points,points[1:]):
        segment=clip(a,b)
        if not segment:continue
        if not path:path=[segment[0]]
        if math.dist(path[-1],segment[0])>2:
            if len(path)>1:roads.append({'Name':props['name'],'Width':40 if props['highway']=='pedestrian' else 30,'Pedestrian':props['highway']=='pedestrian','Points':path,'OsmWay':props['osm_way']})
            path=[segment[0]]
        path.append(segment[1])
    if len(path)>1:roads.append({'Name':props['name'],'Width':40 if props['highway']=='pedestrian' else 30,'Pedestrian':props['highway']=='pedestrian','Points':path,'OsmWay':props['osm_way']})

out={'Attribution':'© OpenStreetMap contributors · ODbL','License':'https://opendatacommons.org/licenses/odbl/1-0/','OriginWgs84':ORIGIN,'GeographicMetresToStuds':SCALE,'NorthAngle':round(math.degrees(math.atan2(-AXIS[0],AXIS[1])),3),'Roads':roads}
target=ROOT/'src/shared/world';target.mkdir(parents=True,exist_ok=True)
(target/'RoadData.luau').write_text('--!strict\n\n-- Geographic data © OpenStreetMap contributors, ODbL-1.0. See assets/references.\nreturn game:GetService("HttpService"):JSONDecode([==['+json.dumps(out,ensure_ascii=False,separators=(',',':'))+']==])\n')
svg=['<svg xmlns="http://www.w3.org/2000/svg" viewBox="-410 -390 820 780"><rect x="-410" y="-390" width="820" height="780" fill="#e1ddc8"/><path d="M-410 -350H410V-390H-410Z" fill="#759da8"/>']
for road in roads:
    pts=' '.join(f'{x},{z}'for x,z in road['Points']);svg.append(f'<polyline points="{pts}" fill="none" stroke="{"#baae91"if road["Pedestrian"]else "#525f63"}" stroke-width="{road["Width"]}" stroke-linecap="round"/>')
svg.append('<text x="-395" y="375" font-size="12">© OpenStreetMap contributors · ODbL</text></svg>')
(ROOT/'assets/exports/district-map.svg').write_text(''.join(svg))
print('ROAD_DATA_COMPLETE',len(roads),'ways',sum(len(r['Points'])-1 for r in roads),'segments')
for road in roads:print(road['Name'],road['Pedestrian'],road['Points'])

import subprocess, shutil
formatter = ROOT/".tools/bin/stylua"
subprocess.run([str(formatter) if formatter.exists() else shutil.which("stylua"), str(target/"RoadData.luau")],check=True)
