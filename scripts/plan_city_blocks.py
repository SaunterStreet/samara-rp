"""Deterministic street-front infill on the existing OSM roads; never scatters buildings.
Reject occupied road envelopes, existing footprints and gameplay access reserves.
"""
from pathlib import Path
import json,math,re,subprocess
ROOT=Path(__file__).resolve().parent.parent
roads=json.loads(re.search(r'\[==\[(.*?)\]==\]',(ROOT/'src/shared/world/RoadData.luau').read_text(),re.S)[1])['Roads']
manifest={a['name']:a for a in json.loads((ROOT/'assets/exports/manifest.json').read_text())['assets']}
def row(asset,x,z,w,d,h,yaw=0,brand=None,scale=None,**extra):
    r=dict(Asset=asset,X=x,Z=z,W=w,D=d,H=h,Yaw=yaw,**extra)
    if brand:r['Brand']=brand
    if scale:r['Scale']=scale
    return r
base=[row('Grocery',-170,-85,44,27,18,180,'Courier'),row('PostCorner',-14,-75,56,30,41,180),row('CarShowroom',210,-85,64,36,18,180,'Auto'),row('Khrushchev5',-180,115,68,30,53),row('Panel9',210,10,56,34,88),row('BrickHouse',-180,-220,62,32,53),row('ModernApartments',224,-220,48,36,88),row('Pizzeria',-121,10,46,28,18,-90,'Pizza'),row('BankBranch',-30,10,44,30,18,90,'Bank'),row('MerchantHouse',-121,115,50,30,35,-90),row('Grocery',-30,115,44,27,18,90,'Market'),row('ShoppingHouse',-125,240,70,38,30,-90,'Mall'),row('MerchantPassage',-30,240,50,30,35,90,Passage=True),row('DrivingSchool',157,335,45,28,18,0,'School'),row('FactoryHall',-335,251,80,62,27,0,'Factory',Open=True),row('GarageRow',-180,330,52,22,12),row('Kiosk',160,-70,14,10,10,180,'Bakery',SignY=7.2),row('Kiosk',-371,200,14,10,10,0,'Bakery',SignY=7.2),row('GarageRow',-340,318,52,22,12),row('Panel9',210,115,56,34,88),row('Khrushchev5',355,225,68,30,53),row('Khrushchev5',355,315,68,30,53,180),row('Khrushchev5',-348,-200,68,30,53),row('Khrushchev5',-348,-310,68,30,53,180),row('BrickHouse',162,-220,62,32,53)]
def bounds(b):
    w,d=b['W'],b['D']
    if abs(b['Yaw'])%180==90:w,d=d,w
    return b['X']-w/2,b['Z']-d/2,b['X']+w/2,b['Z']+d/2

def overlap(a,b,gap=0):return a[0]<b[2]+gap and a[2]>b[0]-gap and a[1]<b[3]+gap and a[3]>b[1]-gap

def point_seg(p,a,b):
    dx,dz=b[0]-a[0],b[1]-a[1];den=dx*dx+dz*dz
    t=max(0,min(1,((p[0]-a[0])*dx+(p[1]-a[1])*dz)/den))if den else 0
    return math.hypot(p[0]-a[0]-t*dx,p[1]-a[1]-t*dz)

def seg_rect(a,b,r):
    t0,t1=0,1
    for p,q in [(-(b[0]-a[0]),a[0]-r[0]),(b[0]-a[0],r[2]-a[0]),(-(b[1]-a[1]),a[1]-r[1]),(b[1]-a[1],r[3]-a[1])]:
        if p==0:
            if q<0:break
        elif p<0:t0=max(t0,q/p)
        else:t1=min(t1,q/p)
    else:
        if t0<=t1:return 0
    def pd(p):return math.hypot(max(r[0]-p[0],0,p[0]-r[2]),max(r[1]-p[1],0,p[1]-r[3]))
    return min(pd(a),pd(b),*(point_seg(p,a,b)for p in [(r[0],r[1]),(r[2],r[1]),(r[2],r[3]),(r[0],r[3])]))
reserves=[(139,-196,209,-172),(-380,-280,-316,-225),(325,250,385,286),(-241,98,-219,132),(-4,223,44,269),(-211,245,-169,285),(328,97,364,133),(-210,-76,-113,-51),(132,-36,281,-8),(119,194,263,309),(-379,210,-290,288),(-346,177,-324,221),(-276,-259,-189,-242),(-112,108,-98,122)]
buildings=base[:];rejected=[]
styles=[('MerchantHouse',.75,.85,.75,None),('CourtyardWing',.8,1,.95,None),('TimberHouse',1,1,1,None),('MerchantHouse',.8,.98,.75,None),('Pharmacy',1,.78,1,'Pharmacy'),('Bakery',1,.8,1,'Bakery'),('CourtyardWing',.85,1,.95,None)]
bands=[('VolgaCourts',-262,0),('RazinaFront',-188,180),('KuibyshevFront',-89,180),('KuibyshevSouth',10,0),('FrunzeCourts',114,0),('ChapaevskayaCourts',219,0),('SouthBacklane',298,180)]
# Side frontages complete the canyon along the actual north-south streets.
for street,x,yaw in [('LeningradWest',-121,-90),('LeningradEast',-31,90),('NekrasovWest',59,-90),('NekrasovEast',147,90),('TolstoyWest',246,-90),('TolstoyEast',330,90),('VentsekaWest',-306,-90),('VentsekaEast',-229,90)]:
    for index,z in enumerate([-267,-207,-97,10,114,222,300]):
        name='MerchantHouse'if index%3==0 else 'TimberHouse'if index%3==1 else 'CourtyardWing'
        sx,sy,sz=(.62,.95,.85)if name=='MerchantHouse'else(.78,1,.85)
        a=manifest[name];lo,hi=a['bounds'];w=(hi[0]-lo[0])*sx;d=(hi[1]-lo[1])*sz;h=(hi[2]-lo[2])*sy
        b=row(name,x,z,round(w,2),round(d,2),round(h,2),yaw,None,[sx,sy,sz],Quarter=street)
        r=bounds(b);reason=None
        if r[1]<-295:reason='boundary'
        elif any(overlap(r,bounds(o),2)for o in buildings):reason='building'
        elif any(overlap(r,o,2)for o in reserves):reason='gameplay-access'
        elif any(seg_rect(a,b,r)<road['Width']/2+6 for road in roads for a,b in zip(road['Points'],road['Points'][1:])):reason='street-sidewalk'
        if reason:rejected.append(dict(Quarter=street,X=x,Z=z,Reason=reason));continue
        buildings.append(b)

for band,z,yaw in bands:
    for index,x in enumerate(range(-354,396,42)):
        name,sx,sy,sz,brand=styles[(index+len(buildings))%len(styles)]
        a=manifest[name];lo,hi=a['bounds'];w=(hi[0]-lo[0])*sx;d=(hi[1]-lo[1])*sz;h=(hi[2]-lo[2])*sy
        b=row(name,x,z,round(w,2),round(d,2),round(h,2),yaw,brand,[sx,sy,sz],Quarter=band)
        r=bounds(b);reason=None
        if r[0]<-393 or r[2]>393 or r[1]<-295 or r[3]>342:reason='boundary'
        elif any(overlap(r,bounds(o),3)for o in buildings):reason='building'
        elif any(overlap(r,o,2)for o in reserves):reason='gameplay-access'
        elif any(seg_rect(a,b,r)<road['Width']/2+7 for road in roads for a,b in zip(road['Points'],road['Points'][1:])):reason='street-sidewalk'
        if reason:rejected.append(dict(Quarter=band,X=x,Z=z,Reason=reason));continue
        buildings.append(b)
# Courtyard gates/furniture are curated usable pockets, not random roadside clutter.
courts=[dict(Name='RiverWorkers',X=174,Z=-184,W=70,D=24),dict(Name='FrunzeYard',X=-230,Z=115,W=22,D=34),dict(Name='MerchantYard',X=20,Z=246,W=48,D=46),dict(Name='SouthYard',X=-190,Z=265,W=42,D=40),dict(Name='TolstoyYard',X=346,Z=115,W=35,D=36),dict(Name='WestHousing',X=-348,Z=-250,W=64,D=50),dict(Name='EastHousing',X=355,Z=268,W=60,D=36)]
out={'Buildings':buildings,'Courtyards':courts,'RejectedCandidates':len(rejected),'Plan':'Named street frontage bands on the retained OSM network; fixed gameplay-access reserves'}
(ROOT/'assets/exports/district-layout.json').write_text(json.dumps(out,ensure_ascii=False,indent=2))
body=json.dumps(out,ensure_ascii=False,separators=(',',':'))
(ROOT/'src/shared/world/DistrictBlocks.luau').write_text('--!strict\n\n-- Generated by scripts/plan_city_blocks.py. Original art placements, not surveyed addresses.\nlocal data = game:GetService("HttpService"):JSONDecode([==['+body+']==])\nfor _, entry in data.Buildings do\n\tif entry.Scale then entry.Scale = Vector3.new(table.unpack(entry.Scale)) end\nend\nreturn table.freeze(data)\n')
subprocess.run([str(ROOT/'.tools/bin/stylua'),str(ROOT/'src/shared/world/DistrictBlocks.luau')],check=True)
(ROOT/'.research/goal51-rejected-lots.json').write_text(json.dumps(rejected,indent=2))
print('PLANNED_BUILDINGS',len(buildings),'infill',len(buildings)-len(base),'courts',len(courts))
