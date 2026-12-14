"""Bake line timetables and the shared rails/wire from the hand-built street survey.

Run with build/city_v3/geo-venv/bin/python tools/studio/roads_order/transit_plan.py.
The checked-in plan is consumed by TransitWorld.install and the offline validator.
"""
import heapq
import json
import math
from collections import Counter, defaultdict
from pathlib import Path
from shapely.geometry import LineString, Point, Polygon
from shapely.strtree import STRtree
from shapely.ops import substring
from road_turns import pavement, road_joins, surveyed_extensions

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
NETWORK = json.loads((HERE.parent / 'city_v3/network.json').read_text())
SHARED_NODES={p for p,n in Counter(tuple(p) for row in NETWORK['streets'] for p in row['points']).items() if n>1}
AVENUE = -684
WEST, EAST = -1976, 2432
PLAN = {'lines': {}, 'stops': {}, 'track': {}, 'junctions': [], 'depot': []}
def xy(p): return [round(float(c), 3) for c in p[:2]]
def norm(p):
    m = math.hypot(*p)
    return (p[0]/m, p[1]/m)
def direction(a,b): return norm((b[0]-a[0],b[1]-a[1]))
def along(p,u,k):return [p[0]+u[0]*k,p[1]+u[1]*k]
def heading(path,s):
    lo=max(0,s-.35);hi=min(path.length,s+.35)
    return direction(path.interpolate(lo).coords[0],path.interpolate(hi).coords[0])
def clean(points):
    pts=[]
    for p in points:
        p=xy(p)
        if not pts or math.dist(pts[-1],p)>.05: pts.append(p)
    return pts
def cubic(a,b,c,d,n=14):
    return [[(1-t)**3*a[j]+3*(1-t)**2*t*b[j]+3*(1-t)*t*t*c[j]+t**3*d[j] for j in (0,1)] for t in [i/n for i in range(n+1)]]
def fillet(points,radius):
    pts=[points[0]]
    for a,b,c in zip(points,points[1:],points[2:]):
        u,v=direction(a,b),direction(b,c)
        dot=max(-1,min(1,u[0]*v[0]+u[1]*v[1]));theta=math.acos(dot)
        if theta<.025:pts.append(b);continue
        if theta>3.07: raise ValueError(('reversal',a,b,c))
        trim=min(radius*math.tan(theta/2),.41*math.dist(a,b),.41*math.dist(b,c))
        rad=trim/math.tan(theta/2); handle=4/3*rad*math.tan(theta/4)
        p,q=along(b,u,-trim),along(b,v,trim)
        pts+=cubic(p,along(p,u,handle),along(q,v,-handle),q,max(3,math.ceil(theta*rad/8)))
    return clean(pts+[points[-1]])
def reversed_pts(p):return list(reversed(p))
def offset(points,k):
    return clean(LineString(points).offset_curve(k,quad_segs=5,join_style='round').coords)
def segment(name,points,ground='reservation'):
    PLAN['track'][name]={'points':clean(points),'ground':ground}
    return PLAN['track'][name]['points']
def turn(name,entry,u):
    # Two tracks are 14 studs apart. A balloon uses a 44-stud bulb and a
    # flared entry/exit throat rather than folding the carriage around a 7-stud arc.
    normal=(-u[1],u[0])
    def local(x,y):return along(along(entry,u,x),normal,y)
    a,b,c,d=(local(0,0),local(80,0),local(80,88),local(0,88))
    es=local(-70,14)
    raw=cubic(a,local(27,0),local(48,-8),local(75,0))
    raw+=cubic(raw[-1],local(134,12),local(138,77),local(80,88),20)
    raw+=cubic(raw[-1],local(47,94),local(15,89),local(-6,64),12)
    raw+=cubic(raw[-1],local(-31,28),local(-37,14),es,16)
    return segment(name,raw)
def addstop(sid,name,path,s,side,curb=None,face=None):
    pos=path.interpolate(s).coords[0];u=heading(path,s);normal=(-u[1],u[0])
    curb=xy(curb or along(pos,normal,side));pos=xy(pos)
    if sid in PLAN['stops']:
        old=PLAN['stops'][sid]
        assert math.dist(pos,old['road'])<1 and math.dist(curb,old['at'])<1,(sid,curb)
    else: PLAN['stops'][sid]={'name':name,'at':curb,'road':pos,'dir':xy(u),'rail':sid.startswith('T_')}
    return sid
def service(id,kind,num,color,points,stops,departure=0):
    assert len(stops)==len(set(stops)) and 6<=len(stops)<=12,(id,stops)
    points=clean(points);p=LineString(points);rs=[]
    for sid in stops:
        st=PLAN['stops'][sid]; q=p.project(Point(st['road']))
        assert p.distance(Point(st['road']))<1,(id,sid)
        rs.append(q)
    assert all(b>a+5 for a,b in zip(rs,rs[1:])),(id,list(zip(stops,rs)))
    spot=p.interpolate(departure).coords[0]
    PLAN['lines'][id]={'kind':kind,'number':str(num),'color':color,'from':PLAN['stops'][stops[0]]['name'],'to':PLAN['stops'][stops[-1]]['name'],'points':points,'stops':stops,'spawn':xy(spot),'dir':xy(heading(p,departure))}
def build_rails():
    # Main westbound (-691) and eastbound (-677) are already present in the place.
    home=[2323,-691]; west=[WEST,-691];east=[EAST,-677]
    base_w=[home,west];base_e=[west,[WEST,-677],east]
    west_bulb=turn('WestBalloon',[-2085,-691],(-1,0))
    # Mirror the bulb above the track to connect back to the proper eastbound rail.
    west_bulb[:]=[[x,-1382-z] for x,z in west_bulb]
    west_neck=segment('WestNeck',[west,[-2085,-691]])
    west_back=segment('WestReturn',[west_bulb[-1],[WEST+100,-677]])
    mainwest=clean(base_w+west_neck+west_bulb+west_back)
    trunk=NETWORK['tram']['stops']
    stops={}
    for x,name in trunk:
        for code,z,face in [('W',-691,-1),('E',-677,1)]:
            k=f'T_{abs(x)}{"m" if x<0 else "p"}{code}'
            p=LineString([(x-face*40,z),(x+face*40,z)])
            stops[(x,code)]=addstop(k,name,p,40,8,[x,z+face*8])
    westlist=[stops[x,'W'] for x,n in reversed(trunk)]
    def mark(id,label,line,at):
        p=LineString(line);return addstop('T_'+id,label,p,p.project(Point(at)),9)
    first=clean(mainwest+[[1300,-677]])
    service('Tram1','Tram',1,'AB3343',first,westlist+[stops[-1750,'E'],stops[-795,'E']])
    # Cross the Wharf at grade, then follow the near bank east. The bridge deck
    # rises behind its concrete parapets from Z=-1220. Neither rail nor a
    # 33-stud carriage rounding the bend may sweep into that approach.
    north=segment('NorthOutbound',fillet([[1140,-691],[1033,-691],[1033,-1174],[1184,-1174]],64),'embedded')
    nb=turn('NorthBalloon',north[-1],(1,0))
    nb[:]=[[x,-2348-z] for x,z in nb]
    opposite=LineString(reversed_pts(offset(north,-14)))
    nr=segment('NorthInbound',substring(opposite,opposite.project(Point(nb[-1])),opposite.length).coords,'embedded')
    ns=mark('Exchange','Котельная',[[1750,-691],[1500,-691]],[1620,-691])
    nt=mark('River','Речной проспект',nb,[1254,-1261])
    nback=stops[1305,'E']
    line=clean([home]+north+nb+nr+[[2340,-677]])
    service('Tram2','Tram',2,'356C96',line,westlist[:2]+[ns,westlist[2],nt,nback])
    # West perimeter stays outside the owner's built block and its sidewalks.
    south=segment('GardenOutbound',fillet([[-1890,-691],[-2203,-691],[-2203,-445],[-2172,-110],[-2160,202],[-2110,414]],75))
    sb=turn('GardenBalloon',south[-1],direction(south[-2],south[-1]))
    # Right-hand return runs 14 studs away from the outward way.
    returnline=offset(south,-14)
    pivot=south[-1]; tip=direction(south[-2],pivot);
    # Mirror the throat across the incoming tangent to meet the parallel return.
    def mirror(points):
        for i,p in enumerate(points):
            d=(p[0]-pivot[0],p[1]-pivot[1]);dot=d[0]*tip[0]+d[1]*tip[1];points[i]=xy([pivot[k]+2*dot*tip[k]-d[k] for k in (0,1)])
    mirror(sb)
    inward=LineString(reversed_pts(returnline));sback=segment('GardenInbound',substring(inward,inward.project(Point(sb[-1])),inward.length).coords)
    s1=mark('Gardens','Садовый разъезд',south,[-2160,-325])
    s2=mark('Glasshouses','Тепличная',south,[-2160,170])
    s3=mark('Allotments','Южные сады',sback,[-2140,210])
    service('Tram3','Tram',3,'51834A',clean([home]+south+sb+sback+[[-1480,-677]]),westlist[:8]+[s1,s2,s3])
    # Continue past the east end on a dedicated industrial reservation. Work cars
    # branch off here into the depot yard, separately from live rolling stock.
    industry=segment('WorksOutbound',fillet([[2370,-677],[2658,-677],[2658,-470],[2658,-290]],76))
    ib=turn('WorksBalloon',industry[-1],direction(industry[-2],industry[-1]))
    ir=offset(industry,-14)
    pivot=industry[-1];tip=direction(industry[-2],pivot);mirror(ib)
    inward=LineString(reversed_pts(ir));iback=segment('WorksInbound',substring(inward,inward.project(Point(ib[-1])),inward.length).coords)
    iw=mark('DepotEast','Парк вагонов',industry,[2560,-677])
    it=mark('FoundryGate','Проходная',industry,[2658,-318])
    irs=mark('EastWorks','Восточная промзона',iback,[2644,-380])
    service('Tram4','Tram',4,'A56F2C',clean(mainwest+[[2290,-677]]+industry+ib+iback+[[2320,-691]]),
            [westlist[0],westlist[3],westlist[6],westlist[8],stops[-795,'E'],stops[375,'E'],stops[1305,'E'],iw,it,irs])
    # Turnout detection and visual blades use the same outgoing polylines.
    for tag,path,assigned in [('North',north,['Tram2']),('Gardens',west_bulb,['Tram1','Tram4']),('Works',industry,['Tram4'])]:
        j=next((i for i in range(1,len(path)) if abs(path[i][1]-path[0][1])>0.4),1)
        p=path[max(0,j-1)]; u=direction(path[0],path[-1]) if j==1 else direction(path[max(0,j-2)],p)
        PLAN['junctions'].append({'id':tag,'at':xy(p),'dir':xy(u),'branch':path[j:min(j+4,len(path))],'line':assigned[0],'lines':assigned})
    siding=segment('DepotLead',fillet([[2490,-677],[2590,-677],[2615,-644],[2615,-535]],44))
    for i in range(2):
        spur=segment('DepotSiding'+str(i+1),fillet([[2615,-641],[2615,-606],[2590-i*17,-570],[2590-i*17,-506]],29))
        PLAN['depot'].append(xy(spur[-1]))
# Ordered via junctions distinguish industrial, river, station and residential workings.
# The same platform on the same carriageway is reused when routes overlap.
NODES={'e':(2432,-684),'f':(1790,-684),'x':(1026,-684),'m':(190,-684),'w':(-1976,-684),
       'q':(1026,-1170),'wh':(-1460,-1190),'shore':(1790,-1080),'mid':(646,-1070),
       'g':(-1860,583),'a':(-1550,622),'sc':(-404,564),'h':(245,523),'k':(615,568),
       'b':(1134,628),'v':(1832,685),'j':(2200,700),'south':(2020,1340),
       'sh':(-520,1328),'ds':(-1455,1425),'cx':(1028,1175),'new':(1370,927),
       'o':(2160,80),'cl':(646,165),'ce':(155,116),'me':(148,-220),'ex':(1040,-264),
       'y':(1760,-438),'d':(2432,-477),'t':(1160,357),'mo':(260,880),'p':(1051,850)}
services={
 'Bus':[(11,'B5702B','e w g h v j o e'),(22,'346CA7','e f m me ce h b t o e'),(34,'42806C','e f x q mid wh w m x f e'),(46,'775986','e o j south cx sh sc h v j e')],
 'Trolley':[(5,'309284','f x m me ce cl o j v f'),(8,'4C72A4','f x q mid m x f'),(12,'BD6C40','f v b h ce m x f'),(16,'6E7C40','f x m w g h k b v f')],
 'Minibus':[(31,'936A3D','e o j south cx sh ds a g w e'),(42,'4E719C','e f x m ce h mo p new south j o e'),(53,'8D5484','e o cl ce me m w wh mid q f e'),(64,'4E8B73','e o j v b h sc sh cx south j e')]}
STREET_NAMES={'TramAvenue':'Магистраль','StationLink':'Вокзальная улица','Merchant':'Купеческая','Council':'Городская управа','OldMarket':'Сенной рынок','Theatre':'Театральная','Exchange':'Биржевая','Foundry':'Литейная','Workshops':'Мастерские','GardenRing':'Садовое кольцо','SouthBank':'Южные сады','WestGate':'Западная застава','Dacha':'Дачная','Chestnuts':'Каштановый переулок','SchoolStreet':'Автошкола','Housing':'Новые кварталы','ParkEdge':'Парковая','MillStreet':'Мельничная','Wharf':'Набережная','RiversideHighway':'Мостовая','FerryRoad':'Паромная'}
def roads():
    graph=defaultdict(list)
    for street in NETWORK['streets']:
        name=street['id']
        if name not in STREET_NAMES:continue
        profile=street['profile'];width=NETWORK['profiles'][profile][0]
        pts=[tuple(p) for p in street['points']]
        if name=='TramAvenue':
            pts=sorted(set(pts+[(v[0],-684) for v in NODES.values() if v[1]==-684]+[(646,-684),(-795,-684)]))
        for a,b in zip(pts,pts[1:]):
            for start,end in ((a,b),(b,a)):graph[start].append((end,name,width))
    return graph
def path_between(g,a,b,avoid):
    q=[(0,a,[])];seen=set()
    while q:
        cost,p,path=heapq.heappop(q)
        if p==b:return path
        if p in seen:continue
        seen.add(p)
        for to,name,width in g[p]:
            if to in seen or (p,to) in avoid:continue
            heapq.heappush(q,(cost+math.dist(p,to),to,path+[(p,to,name,width)]))
    raise ValueError(('no road',a,b))
def surveyed_buildings():
    # The same oriented bounds used to accept the saved City in Studio. Only
    # the survey is a local build input; the installed plan is self-contained.
    geometry=json.loads((ROOT/'build/city_acceptance/geometry-delivered.json').read_text())
    footprints=[]
    for row in geometry['buildings']:
        f=row['cf'];w,_,d=row['size']
        footprints.append(Polygon([(f[0]+f[3]*x+f[5]*z,f[2]+f[9]*x+f[11]*z) for x,z in
                                   [(-w/2,-d/2),(w/2,-d/2),(w/2,d/2),(-w/2,d/2)]]))
    return STRtree(footprints)

def street_bend(a,b,c,width):
    # Follow the same rounded road centre used to bake the visible pavement.
    # An offset quadratic keeps the full-width bus in its own lane at intermediate bends.
    u,v=direction(a,b),direction(b,c)
    cut=min(42,math.dist(a,b)*.22,math.dist(b,c)*.22)
    first,last=along(b,u,-cut),along(b,v,cut)
    lane=width/2-5.7
    result=[]
    for i in range(19):
        t=i/18
        p=[(1-t)**2*first[j]+2*t*(1-t)*b[j]+t*t*last[j] for j in (0,1)]
        dx,dz=norm([(1-t)*u[j]+t*v[j] for j in (0,1)])
        result.append(along(p,(-dz,dx),lane))
    return result
def line_on_road(itinerary,graph):
    via=[NODES[k] for k in itinerary.split()];edges=[]
    for a,b in zip(via,via[1:]):
        avoid={(edges[-1][1],edges[-1][0])} if edges else set()
        edges+=path_between(graph,a,b,avoid)
    # Skip the immediate reversal at the last dispatch vertex when a sensible
    # terminating trip is already complete. Do not drive a U-turn over a median.
    pts=[];basis=[];normals=[];spans=[]
    for a,b,name,width in edges:
        u=direction(a,b);n=(-u[1],u[0]);lane=width/2-5.7
        start,end=along(a,n,lane),along(b,n,lane)
        if basis and sum(v*w for v,w in zip(basis[-1],u))<-.95:
            raise ValueError(('road doubles back',itinerary,a,b))
        basis.append(u);normals.append(n);spans.append((start,end,name,width,a,b))
    # Each connector starts and finishes in the original travel lane. Within
    # sharp junctions, reserve the swept curve of the actual full-size bus.
    for i,(s,e,name,width,a,b) in enumerate(spans):
        u=basis[i];d=math.dist(s,e);cut=min(17,d*.19)
        entry=along(s,u,cut);exit=along(e,u,-cut)
        if i==0:
            pts.append(entry)
        if i+1<len(spans):
            ns,ne=spans[i+1][:2];v=basis[i+1];ncut=min(17,math.dist(ns,ne)*.19)
            upcoming=along(ns,v,ncut)
            if b not in SHARED_NODES and spans[i+1][2]==name and abs(u[0]*v[1]-u[1]*v[0])>.025 and sum(i*j for i,j in zip(u,v))>.65:
                rounded=street_bend(a,b,spans[i+1][5],width)
            else:
                rounded=round_road(tuple(s),tuple(e),tuple(ns),tuple(ne),width,spans[i+1][3])
            if rounded:
                pts.extend(rounded)
            else:
                gap=math.dist(exit,upcoming)
                pts.extend(cubic(exit,along(exit,u,min(15,gap*.48)),along(upcoming,v,-min(15,gap*.48)),upcoming,6))
        else:
            pts.append(exit)
    return LineString(clean(pts)).simplify(.12)

def build_roads(platforms):
    graph=roads()
    PLAN['stops'].update(platforms['stops'])
    for kind,definitions in services.items():
        for index,(number,color,via) in enumerate(definitions,1):
            key=kind+str(index)
            route=line_on_road(via,graph)
            service(key,kind,number,color,route.coords,platforms['lines'][key])
def visual_plan():
    from shapely import union_all, constrained_delaunay_triangles
    from shapely.ops import linemerge
    def lines(geo):
        if geo.geom_type=='LineString':return [geo] if not geo.is_empty and geo.length>.25 else []
        return [seg for part in getattr(geo,'geoms',[]) for seg in lines(part)]
    def wires(geo):
        return [clean(l.coords) for l in lines(geo)]
    def poly(geo):
        return [xy(p) for p in list(geo.exterior.coords)[:-1]]
    road_masks=[]
    for st in NETWORK['streets']:
        if st['id']=='TramAvenue' or st['profile']=='WALK':continue
        width=NETWORK['profiles'][st['profile']][0]
        road_masks.append(LineString(st['points']).buffer(width/2+.25,cap_style='flat'))
    roads_union=union_all(road_masks)
    old_tracks=union_all([LineString([(WEST,z),(EAST,z)]) for z in [-691,-677]])
    new_center=union_all([LineString(row['points']) for row in PLAN['track'].values()]).difference(old_tracks.buffer(.08,cap_style='flat'))
    # GEOS nodes all intersections and merges any repeated stretches, including
    # track, contact wire and the common first legs of the depot sidings.
    new_center=linemerge(new_center)
    rails=union_all([l.offset_curve(side,quad_segs=4) for l in lines(new_center) for side in [-2.7,2.7]])
    ballast=new_center.buffer(5.3,quad_segs=3,cap_style='flat').difference(roads_union).difference(old_tracks.buffer(5.3,cap_style='flat'))
    pieces=constrained_delaunay_triangles(ballast.simplify(.25,preserve_topology=True))
    legs=[l for key,t in PLAN['lines'].items() if t['kind']=='Trolley' for l in [LineString(t['points'])]]
    trolley=union_all(legs);stock=json.loads((ROOT/'build/city_v3/streets.json').read_text())
    existing=union_all([LineString([a[:2],a[2:4]]) for a in stock['trolley']])
    trolley=trolley.difference(existing.buffer(.8,cap_style='flat'))
    overhead=linemerge(trolley)
    poles=[]
    for kind,line,height in [('tram',new_center,18.6),('trolley',overhead,19.4)]:
        for path in sorted(lines(line),key=lambda l:-l.length):
            for s in [path.length/2] if path.length<78 else range(26,round(path.length),66):
                p=path.interpolate(s).coords[0]; u=heading(path,s);n=(-u[1],u[0])
                if any(math.dist(p,q[:2])<48 for q in poles):continue
                if kind=='tram':
                    candidates=[along(p,n,k) for k in (8,-8,14,-14,24,-24)]
                else:candidates=[along(p,n,k) for k in (10,13,16,-40)]
                anchor=next((c for c in candidates if not roads_union.contains(Point(c)) and
                    not surveyed.query(Point(c).buffer(1.6),predicate='intersects').size),None)
                if anchor:poles.append([*xy(p),*xy(anchor),height])
    return {'main':wires(new_center),'rails':wires(rails),'bed':[poly(g) for g in pieces.geoms if g.area>.02],
            'trolley':wires(overhead),'poles':poles}
def main():
    global surveyed, round_road
    streets=json.loads((ROOT/'build/city_v3/streets.json').read_text())
    environment=json.loads((HERE.parent/'city_fixes/environment.json').read_text())
    platforms=json.loads((HERE/'curb-platforms.json').read_text())
    area=pavement(streets['layers']['Asphalt']+environment['asphalt'])
    round_road=road_joins(area,[s['road'] for s in platforms['stops'].values()])
    build_rails();build_roads(platforms);surveyed=surveyed_buildings()
    scheduled={sid for row in PLAN['lines'].values() for sid in row['stops']}
    PLAN['stops']={k:v for k,v in PLAN['stops'].items() if k in scheduled}
    # Surveyed clear R15 positions on existing T6 platforms. The stop sign and
    # rail stopping point stay at the platform centre; riders enter at the gap.
    clear_boardings={'T_1750mW':-1747,'T_1750mE':-1747,'T_1270mW':-1282,
        'T_795mE':-792,'T_375mW':-372,'T_375pW':363,'T_375pE':363,
        'T_1305pW':1308,'T_1305pE':1308,'T_2015pW':2003}
    for sid,x in clear_boardings.items():
        stop=PLAN['stops'][sid]
        stop['board']=[x,stop['at'][1]]
        stop['height']=1.4
    # Neighbourhood names distinguish opposite termini along a long industrial street.
    terminals={'R_1271_-721':'Деловая','R_1545_-647':'Деловой квартал',
        'R_1547_-721':'Биржевой проспект','R_1688_-229':'Инструментальная',
        'R_1776_-622':'Литейный проезд','R_1994_-647':'Литейная слобода',
        'R_1994_-721':'Литейная','R_2273_-95':'Улица Мастерских',
        'R_2297_-106':'Восточная диспетчерская','R_2365_-238':'Складской проезд',
        'R_2395_-379':'Автобусный парк'}
    for sid,label in terminals.items():
        PLAN['stops'][sid]['name']=label
    for line in PLAN['lines'].values():
        line['from']=PLAN['stops'][line['stops'][0]]['name']
        line['to']=PLAN['stops'][line['stops'][-1]]['name']
    base=surveyed_extensions(area,NETWORK,PLAN['lines'])
    (HERE/'surveyed-route-pavement.json').write_text(json.dumps(base,separators=(',',':'))+'\n')
    PLAN['visual']=visual_plan()
    (HERE/'transit-network.json').write_text(json.dumps(PLAN,ensure_ascii=False,separators=(',',':'))+'\n')
    print([(k,len(v['points']),len(v['stops'])) for k,v in PLAN['lines'].items()])
if __name__=='__main__':main()
