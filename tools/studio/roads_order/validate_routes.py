"""Validate the shipped schedules against their road, overhead and rail geometry.

Runs with stdlib Python in CI; optional native Studio tests exercise the actual
vehicle, streamer, desk, stop UI and payment.
"""
import json
import math
from collections import Counter
from pathlib import Path

HERE=Path(__file__).resolve().parent
KINDS={"Tram","Bus","Minibus","Trolley"}


def segments(points):
    return list(zip(points,points[1:]))


def nearest(point, edges):
    best=(math.inf,0)
    traversed=0
    for a,b in edges:
        dx,dz=b[0]-a[0],b[1]-a[1]
        length=math.hypot(dx,dz)
        if length<.001:continue
        t=max(0,min(1,((point[0]-a[0])*dx+(point[1]-a[1])*dz)/(length*length)))
        d=math.hypot(point[0]-a[0]-dx*t,point[1]-a[1]-dz*t)
        best=min(best,(d,traversed+length*t))
        traversed+=length
    return best


def samples(points, step):
    for a,b in segments(points):
        count=max(1,math.ceil(math.dist(a,b)/step))
        for i in range(count):
            f=i/count
            yield (a[0]+(b[0]-a[0])*f,a[1]+(b[1]-a[1])*f)
    yield points[-1]


def grid(edges, padding):
    buckets={}
    for a,b,tolerance in edges:
        for x in range(math.floor((min(a[0],b[0])-padding)/100),math.floor((max(a[0],b[0])+padding)/100)+1):
            for z in range(math.floor((min(a[1],b[1])-padding)/100),math.floor((max(a[1],b[1])+padding)/100)+1):
                buckets.setdefault((x,z),[]).append((a,b,tolerance))
    return buckets


def supported(point,index):
    return any(nearest(point,[(a,b)])[0]<=tol for a,b,tol in index.get((math.floor(point[0]/100),math.floor(point[1]/100)),()))


def signed_area(a,b,c):
    return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])


def on_triangle(p, tri):
    a,b,c=tri
    turns=[signed_area(a,b,p),signed_area(b,c,p),signed_area(c,a,p)]
    return min(turns)>=-.002 or max(turns)<=.002


def minimum_corner_radius(points):
    radii=[]
    for a,b,c in zip(points,points[1:],points[2:]):
        area=abs(signed_area(a,b,c))
        if area>.0001:
            radii.append(math.dist(a,b)*math.dist(b,c)*math.dist(c,a)/(2*area))
    return min(radii,default=math.inf)


def validate(plan,streets):
    public=plan['lines'];stops=plan['stops'];types=Counter(line['kind'] for line in public.values())
    assert set(types)==KINDS and all(4<=n<=5 for n in types.values()),types
    assert len({(l['kind'],l['number']) for l in public.values()})==len(public)
    assert len({(l['kind'],tuple(l['stops'])) for l in public.values()})==len(public)
    rail=streets['tram']
    rails=[([rail['west'],rail['z']+shift],[rail['east'],rail['z']+shift],.60) for shift in (-7,7)]
    rails += [(a,b,.60) for v in plan['track'].values() for a,b in segments(v['points'])]
    road=[(a,b,streets['profiles'][v['profile']][0]/2+1.5) for v in streets['streets'] if v['profile'] not in ('WALK','YD','YD2') for a,b in segments(v['points'])]
    networks={'Tram':grid(rails,3),'Road':grid(road,60)}
    widened=json.loads((HERE/'surveyed-route-pavement.json').read_text())
    patches=list(widened)
    for name in ('turn-curbs.json','turn-curbs-bank.json'):
        patches.extend(json.loads((HERE/name).read_text())['asphalt'])
    at_station=set()
    for id,line in public.items():
        ids=line['stops'];pts=line['points'];edges=segments(pts)
        assert 6<=len(ids)<=12 and len(set(ids))==len(ids),(id,ids)
        assert line['from']==stops[ids[0]]['name'] and line['to']==stops[ids[-1]]['name']
        assert 2<=len(pts)<=512 and all(math.dist(a,b)>.005 for a,b in edges),id
        assert len(line['color'])==6 and int(line['color'],16)>=0
        marks=[]
        for sid in ids:
            s=stops[sid];d,progress=nearest(s['road'],edges)
            assert d<.55,(id,sid,d)
            assert 3.5<=math.dist(s['road'],s['at'])<=23,(id,sid)
            assert .98<=math.hypot(*s['dir'])<=1.02,(sid,s['dir'])
            if 'board' in s:
                ux,uz=s['dir']
                dx,dz=[b-a for a,b in zip(s['at'],s['board'])]
                assert s['rail'] and abs(dx*uz-dz*ux)<.05 and math.hypot(dx,dz)<=15,(sid,'boarding outside platform')

            marks.append(progress)
            if math.dist(s['at'],[-795,-684])<70:at_station.add(line['kind'])
        assert all(v>u+5 for u,v in zip(marks,marks[1:])),(id,marks)
        which='Tram' if line['kind']=='Tram' else 'Road'
        if which=='Road':
            assert minimum_corner_radius(pts)>=31.25,(id,'turn too tight for wheelbase',minimum_corner_radius(pts))
        for p in samples(pts,8):
            on_network=supported(p,networks[which])
            if not on_network and which=='Road':
                on_network=any(on_triangle(p,tri) for tri in patches)
            assert on_network,(id,'off physical network',p)
        if which=='Tram':
            for a,b,c in zip(pts,pts[1:],pts[2:]):
                u=(b[0]-a[0],b[1]-a[1]);v=(c[0]-b[0],c[1]-b[1])
                angle=math.acos(max(-1,min(1,sum(i*j for i,j in zip(u,v))/math.hypot(*u)/math.hypot(*v))))
                assert angle<math.radians(25),(id,'rail discontinuity',b,math.degrees(angle))
    assert at_station==KINDS,at_station
    assert all(sid in {k for line in public.values() for k in line['stops']} for sid in stops)
    # The surveyed solid bridge and parapets start at Z=-1220, X=988..1064.
    # Reserve the full half-width and the end sweep of the 33-stud coach.
    for name in ('NorthOutbound','NorthBalloon','NorthInbound'):
        for x,z in samples(plan['track'][name]['points'],1):
            clearance=math.hypot(max(988-x,0,x-1064),max(z+1220,0))
            assert clearance>=12,(name,'Volga bridge parapet clearance',x,z,clearance)
    for junction in plan['junctions']:
        assert junction['line'] in public and len(junction['branch'])>=2
    assert len(plan['depot'])==2 and {'WestBalloon','NorthBalloon','GardenBalloon','WorksBalloon'}<=plan['track'].keys()
    return len(public),len(stops)


if __name__=='__main__':
    import argparse
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--wheel-support',action='store_true',help='Use the original local street bake, Shapely and NumPy to check tyre positions at two-stud intervals.')
    options=parser.parse_args()
    plan=json.loads((HERE/'transit-network.json').read_text())
    count,platforms=validate(plan,json.loads((HERE.parent/'city_v3/network.json').read_text()))
    print(f'PASS transit: {count} distinct timetables; {platforms} physical platforms; ordered stops, continuous road/rail paths and station interchange')

    if options.wheel_support:
        from road_turns import check_wheel_support
        stock=json.loads((HERE.parents[2]/'build/city_v3/streets.json').read_text())
        total=stock['layers']['Asphalt']+json.loads((HERE.parent/'city_fixes/environment.json').read_text())['asphalt']
        for name in ('turn-curbs.json','turn-curbs-bank.json'):
            total.extend(json.loads((HERE/name).read_text())['asphalt'])
        for key,(tested,on_edge,gap) in check_wheel_support(total,plan['lines']).items():
            print(f'{key}: {tested} wheel positions; {on_edge} centres outside exact asphalt; maximum gap {gap} stud')
