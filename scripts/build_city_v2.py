#!/usr/bin/env python3
"""Compile layout.json into disjoint surface prisms and terrain columns.

Outputs under build/ are EDIT authoring input, never runtime payloads. Studio
solid-models the prisms and exports a model + TerrainRegion consumed by Rojo.
"""
from pathlib import Path
import argparse
import json
import math
import random
import struct
import hashlib
import numpy as np
import shapely
from shapely.geometry import Polygon, Point, LineString, box
from shapely.ops import nearest_points, substring
from city_v2_paint import paint_atlases
from city_v2_sources import generator_hash
from city_v2_geometry import build_surfaces, polygons, triangles, clean, merge, buffer, point_tangent, local_polygon, smooth_path

ROOT=Path(__file__).resolve().parents[1]


def compile_layout(path, out):
    layout=json.loads(path.read_text())
    print('Compile surfaces: '+path.name,flush=True)
    surfaces,roads,nodes=build_surfaces(layout)
    paint=next(s['geometry'] for s in surfaces if s.get('authoringOnly'))
    surfaces=[s for s in surfaces if not s.get('authoringOnly')]
    primitives=[]
    def primitive(name,position,size,color,material='Metal',yaw=0,collide=True,shape='Block'):
        primitives.append(dict(name=name,position=position,size=size,color=color,material=material,yaw=yaw,collide=collide,shape=shape))
    # A continuous visible barrier; the only gap is the explicit stair landing.
    if layout.get('quay'):
        water_edge=LineString(layout['quay']).offset_curve(-layout.get('quayWidth',16)/2+.4)
        dryroad=merge([s['geometry'] for s in surfaces if s['id'] in ('Asphalt','Paint','Paving','Curb')])
        edge=water_edge.difference(buffer(dryroad,.8))
        stair=layout.get('quayStairs')
        if stair:
            # Water is north of the MVP promenade; 12 half-stud treads.
            x,z=stair
            for i in range(12):
                top=.8-(i+1)*.5
                g=box(x-5,z-8-(i+1)*1.4,x+5,z-8-i*1.4)
                surfaces.append(dict(id=f'Stair{i:02d}',geometry=g,top=top,depth=2,material='Concrete',variant='SamaraPavingB2',color=[225,222,207]))
            surfaces.append(dict(id='StairLanding',geometry=box(x-5,z-36,x+5,z-24.8),top=-5.2,depth=2,material='Concrete',variant='SamaraPavingB2',color=[225,222,207]))
            edge=edge.difference(box(x-6,z-12,x+6,z+2))
            for side in (-1,1):
                for i in range(7):
                    primitive('StairRailPost',[x+side*5.5,.8-i+1.4,z-8-i*2.8],[.4,2.8,.4],[65,77,81])
        guard=buffer(edge,.35,cap_style=2,join_style=2)
        surfaces.append(dict(id='QuayGuard',geometry=guard,top=3.9,depth=3.1,material='Metal',color=[66,79,81]))
    # Signal approach positions follow the road geometry, never a global X/Z
    # guess. Clocked heads are the only changing parts of this static scene.
    signal_exclusion = next(s['geometry'] for s in surfaces if s['id'] == 'Asphalt').buffer(3)
    for rail in layout.get('rails', []):
        if rail['id'] == 'TramLoop':
            axis = smooth_path(rail['points'], fixed=layout.get('railJunctions', []), radius=85)
            signal_exclusion = signal_exclusion.union(axis.buffer(9))
    signal_positions = []
    for ji,node in enumerate(nodes):
        groups=[]
        phase_by_road={}
        for rid,line in roads.items():
            if line.distance(Point(node))>.05:continue
            _,t=point_tangent(line,line.project(Point(node)))
            angle=math.atan2(t[1],t[0])%math.pi
            group=next((i for i,a in enumerate(groups) if min(abs(a-angle),math.pi-abs(a-angle))<math.radians(25)),None)
            if group is None:group=len(groups);groups.append(angle)
            phase_by_road[rid]=group
        for ri,(rid,line) in enumerate(roads.items()):
            if line.distance(Point(node))>.05: continue
            definition=next(r for r in layout['roads'] if r['id']==rid)
            distance=line.project(Point(node))
            for sign in (-1,1):
                setback=max(r['width']/2 for r in layout['roads'] if roads[r['id']].distance(Point(node))<.1)+layout.get('junctionRadius',24)+10
                at=distance+sign*(setback+30)
                if not 5<at<line.length-5: continue
                p,t=point_tangent(line,at)
                side=definition['width']/2+13
                nx,nz=t[1]*sign,-t[0]*sign
                x,z=p[0]+nx*side,p[1]+nz*side
                # The verge of this road can still be another road's lane at
                # a skewed junction. Check the complete baked carriageway,
                # not only the axis that owns this signal.
                forbidden = signal_exclusion
                for previous in signal_positions:
                    forbidden = forbidden.union(Point(previous).buffer(3.5))
                if forbidden.covers(Point(x,z)):
                    safe = nearest_points(Point(x,z), forbidden.boundary)[1]
                    assert safe.distance(Point(x,z)) < 45, ('Signal cannot clear streets', x,z)
                    x,z = safe.x,safe.y
                signal_positions.append((x,z))
                # Front (-Z) faces the approaching lane, never the junction.
                lane=max(7.5,definition['width']/2-7.5)
                look=(p[0]+t[0]*sign*20+nx*lane-x,p[1]+t[1]*sign*20+nz*lane-z)
                yaw=math.atan2(-look[0],-look[1])
                primitive('SignalPole',[x,6,z],[.45,12,.45],[78,88,92])
                primitive('SignalCase',[x,10.1,z],[1.7,4.6,1.1],[35,43,46],yaw=yaw)
                for n,(name,color) in enumerate([('Red',[235,65,55]),('Amber',[255,189,49]),('Green',[62,211,107])]):
                    primitive('Signal'+name,[x-math.sin(yaw)*.64,11.55-n*1.4,z-math.cos(yaw)*.64],[1.05,1.05,.13],color,'Glass',yaw,False)
                    primitives[-1]['axis']='A0' if ri%2==0 else 'S1'
                    primitives[-1]['junction']=f'J{ji+1:02d}'
                    primitives[-1]['phaseGroup']=phase_by_road[rid]
                    primitives[-1]['phaseCount']=len(groups)
    # Grassy verges and irregular shrubs are limited to the dirt edge.
    rng=random.Random(902)
    for dirt in layout.get('dirt',[]):
        line=LineString(dirt['points'])
        for at in np.arange(12,line.length,16):
            p,t=point_tangent(line,float(at))
            for sign in (-1,1):
                offset=sign*(dirt['width']/2+rng.uniform(2,5))
                x,z=p[0]-t[1]*offset,p[1]+t[0]*offset
                primitive('DirtVerge',[x,.5,z],[rng.uniform(1.5,3),rng.uniform(1.3,2.2),rng.uniform(1.5,3)],[84,111,58],'Grass',collide=False,shape='Ball')
    # Distant placeholder forest only; no buildings or gameplay are introduced.
    for group in layout.get('forest',[]):
        x,z=group['center'];radius=group.get('radius',70)
        for _ in range(group.get('count',10)):
            angle=rng.random()*math.tau;rr=radius*math.sqrt(rng.random())
            xx,zz=x+math.cos(angle)*rr,z+math.sin(angle)*rr
            y=terrain_base(layout,np.array([xx]),np.array([zz]))[0]
            height=rng.uniform(10,18)
            primitive('ForestTrunk',[xx,y+height*.3,zz],[1.4,height*.6,1.4],[93,80,61],'Wood',collide=False)
            primitive('ForestCrown',[xx,y+height*.7,zz],[height*.55,height*.75,height*.55],[54+rng.randrange(20),91+rng.randrange(20),56],'Grass',collide=False,shape='Ball')
    # Ground rails are one disjoint polygonal layer. Rounded joins are fused
    # before tiling, so even the two depot branches cannot double a surface.
    paved=merge([s['geometry'] for s in surfaces])
    rail_shapes=[];ballast=[];platforms=[]
    for stop in layout.get('stops',[]):
        if stop['line']=='Tram':
            definition=next(r for r in layout['rails'] if r['id']=='TramLoop')
            line=LineString(definition['points']);at=line.project(Point(stop['position']))
            p,t=point_tangent(line,at)
            shape=local_polygon(p,t,[(-40,6),(40,6),(40,16),(-40,16)])
            platforms.append(shape)
            stop['boarding']=[p[0]-t[1]*11,p[1]+t[0]*11]
        else:
            bay=next(p for p in layout['pockets'] if p['id']==stop['bay'])
            stop['boarding']=bay['boarding']
        bx,bz=stop['boarding']
        primitive('StopPost',[bx,3.5,bz],[.25,7,.25],[82,96,104],collide=False)
        primitive('StopPlate',[bx,6.4,bz],[1.5,1.8,.15],[50,112,177],collide=False)
        primitives[-1]['stopId']=stop['id']
    platform=merge(platforms)
    # Ground-level stops intersect streets only as a recessed boarding crossing.
    platform=clean(platform.difference(buffer(paved,.02)))
    if not platform.is_empty:
        surfaces.append(dict(id='TramPlatform',geometry=platform,top=.8,depth=3,material='Concrete',variant='SamaraPavingB2',color=[255,255,255]))
    groundrails=[]
    for rail in layout.get('rails',[]):
        if rail['id']=='R01':continue
        line=smooth_path(rail['points'],fixed=layout.get('railJunctions',[]),radius=85);groundrails.append(line)
        gauge=rail.get('gauge',6)
        for side in (-1,1):rail_shapes.append(buffer(line.offset_curve(side*gauge/2),.115,cap_style=2))
        ballast.append(buffer(line,gauge/2+2,cap_style=2))
        for at in np.arange(0,line.length,28):
            p,t=point_tangent(line,float(at));yaw=math.atan2(-t[0],-t[1])
            # Buried sleepers (.09 below the road) cannot fight its top face.
            primitive('Sleeper',[p[0],-.23,p[1]],[gauge+2,.28,1.2],[89,81,68],'Wood',yaw,False)
    rail_geometry=merge(rail_shapes)
    if not rail_geometry.is_empty:
        surfaces.append(dict(id='TramRail',geometry=rail_geometry,top=.16,depth=.32,material='Metal',color=[118,129,133]))
        surfaces.append(dict(id='Ballast',geometry=clean(merge(ballast).difference(merge([paved,platform]))),top=-.04,depth=2,material='Pebble',color=[130,124,112]))
    # Railway overpass: genuinely pitched deck segments, no stairs in the rail.
    # Pier footprints cannot occupy road lanes, pavements or the river.
    for rail in layout.get('rails',[]):
        if rail['id']!='R01':continue
        line=LineString(rail['points']);gauge=rail.get('gauge',6)
        low_end=rail['height'][1][0]
        low=substring(line,0,low_end)
        low_height=rail['height'][0][1]
        surfaces.append(dict(id='R01ApproachDeck',geometry=buffer(low,6.5,cap_style=2,join_style=2),top=low_height-.15,depth=1.5,material='Concrete',color=[132,138,133]))
        low_rails=merge([buffer(low.offset_curve(sign*gauge/2),.115,cap_style=2,join_style=2) for sign in (-1,1)])
        surfaces.append(dict(id='R01ApproachRail',geometry=low_rails,top=low_height+.16,depth=.16,material='Metal',color=[118,129,133]))
        flat_start=rail['height'][-2][0]
        flat=substring(line,flat_start,line.length)
        surfaces.append(dict(id='R01Deck',geometry=buffer(flat,6.5,cap_style=2,join_style=2),top=17.85,depth=1.5,material='Concrete',color=[132,138,133]))
        rail_flat=merge([buffer(flat.offset_curve(sign*gauge/2),.115,cap_style=2,join_style=2) for sign in (-1,1)])
        surfaces.append(dict(id='R01Rail',geometry=rail_flat,top=18.16,depth=.16,material='Metal',color=[118,129,133]))
        # Continuous edge parapets and closely spaced sleepers make the rail
        # deck legible as a supported structure, not a floating road slab.
        for segment,height,label in ((low,low_height,'Approach'),(flat,18,'Deck')):
            guards=merge([buffer(segment.offset_curve(sign*6.1),.3,cap_style=2,join_style=2) for sign in (-1,1)])
            surfaces.append(dict(id='R01'+label+'Parapet',geometry=guards,top=height+1.4,depth=1.55,material='Concrete',color=[173,178,170]))
        for at in np.arange(3,line.length-3,9):
            p,t=point_tangent(line,float(at));h=rail_height(rail,float(at))
            primitive('R01Sleeper',[p[0],h-.04,p[1]],[gauge+2,.18,1.1],[86,79,69],'Wood',math.atan2(-t[0],-t[1]),False)
        for at in np.arange(24,line.length-24,96):
            p,t=point_tangent(line,float(at));h=rail_height(rail,float(at))
            # No column inside road/walk envelopes. Pairs on either bank of a
            # crossing carry the clear span. Foundations are buried in Terrain.
            if buffer(paved,14).intersects(Point(p)):continue
            yaw=math.atan2(-t[0],-t[1])
            for side in (-1,1):
                primitive('R01Column',[p[0]-t[1]*side*4.8,(h-2.1)/2-1,p[1]+t[0]*side*4.8],[2.4,h-.1,2.4],[125,129,124],'Concrete',yaw)
                primitive('R01Footing',[p[0]-t[1]*side*4.8,-.45,p[1]+t[0]*side*4.8],[5,.8,5],[116,121,115],'Concrete',yaw)
            primitive('R01Crosshead',[p[0],h-2.15,p[1]],[13,1.2,3.2],[128,133,126],'Concrete',yaw)
        cuts=sorted(set([0,line.length]+[float(v) for v in np.arange(0,line.length,48)]+[float(v[0]) for v in rail['height'] if v[0]<line.length]))
        for at,end in zip(cuts,cuts[1:]):
            p,t=point_tangent(line,at);q,_=point_tangent(line,end)
            span=math.hypot(q[0]-p[0],q[1]-p[1]);h0,h1=rail_height(rail,at),rail_height(rail,end)
            if span<.05:continue
            tangent=((q[0]-p[0])/span,(q[1]-p[1])/span)
            yaw=math.atan2(-tangent[0],-tangent[1]);pitch=math.atan2(h1-h0,span)
            if at>=flat_start or end<=low_end:
                continue
            height=(h0+h1)/2;length=math.hypot(span,h1-h0)
            for side in (-1,1):
                primitive('R01Rail',[(p[0]+q[0])/2-tangent[1]*side*gauge/2,height+.08,(p[1]+q[1])/2+tangent[0]*side*gauge/2],[.23,.16,length],[118,129,133],'Metal',yaw,False)
                primitives[-1]['pitch']=pitch
            if height>1:
                primitive('R01Deck',[(p[0]+q[0])/2,height-.9,(p[1]+q[1])/2],[13,1.5,length],[132,138,133],'Concrete',yaw)
                primitives[-1]['pitch']=pitch
                for side in (-1,1):
                    primitive('R01RampParapet',[(p[0]+q[0])/2-tangent[1]*side*6.1,height+.6,(p[1]+q[1])/2+tangent[0]*side*6.1],[.6,1.55,length],[173,178,170],'Concrete',yaw)
                    primitives[-1]['pitch']=pitch
    print('Tessellating surfaces',flush=True)
    # Resolve ownership at double precision once, after every additive feature.
    # Independent grid rounding of adjacent tile cuts otherwise introduces
    # sub-millistud slivers at Paint/Asphalt and Curb/Paving boundaries.
    occupied={}
    for surface in surfaces:
        y=surface['top'];g=shapely.set_precision(surface['geometry'],0)
        previous=occupied.get(y,Polygon())
        surface['geometry']=shapely.make_valid(g.difference(previous))
        occupied[y]=shapely.union(previous,surface['geometry'])
    # Logical aliases (Bus/Trolley Station) share physical sign fixtures.
    unique=[];seen=set()
    for item in primitives:
        signature=json.dumps({k:item.get(k) for k in ('name','position','size','yaw','pitch','shape')},sort_keys=True)
        if signature not in seen:unique.append(item);seen.add(signature)
    primitives=unique
    chunks=[];inventory=[];size=layout.get('chunkSize',128)
    for surface in surfaces:
        geometry=surface['geometry']
        print('  '+surface['id'],flush=True)
        if geometry.is_empty:continue
        x1,z1,x2,z2=geometry.bounds
        for ix in range(math.floor(x1/size),math.floor(x2/size)+1):
            for iz in range(math.floor(z1/size),math.floor(z2/size)+1):
                cut=shapely.make_valid(geometry.intersection(box(ix*size,iz*size,(ix+1)*size,(iz+1)*size)))
                pieces=polygons(cut)
                tri=[t for poly in pieces for t in triangles(poly)]
                if not tri:continue
                entry={k:v for k,v in surface.items() if k!='geometry'}
                if entry.get('decal')=='wear' and (ix*13+iz*7)%7!=0:
                    entry.pop('decal')
                entry.update(id=f"{surface['id']}/{ix}/{iz}",triangles=tri,seed=list(pieces[0].representative_point().coords)[0],tile=[ix,iz])
                chunks.append(entry)
                inventory.append(dict(id=entry['id'],layer=surface['id'],y=surface['top'],triangles=tri))
    out.mkdir(parents=True,exist_ok=True)
    print('Compile terrain columns',flush=True)
    columns=terrain_columns(layout,surfaces,out/'columns.bin')
    atlas_files=paint_atlases(chunks,paint,size,out,ROOT)
    scene=dict(paintAtlases=atlas_files,revision=layout['revision'],name=layout['sceneName'],bounds=layout['bounds'],spawn=layout['spawn'],fixtures=layout.get('fixtures',[]),stops=layout.get('stops',[]),chunks=chunks,primitives=primitives,terrain=columns,nodes=nodes)
    images=ROOT/'assets/city-v2/surface-assets.json'
    if images.exists():scene['decalIds']=json.loads(images.read_text())['decals']
    scene['sourceHash']=hashlib.sha256(path.read_bytes()).hexdigest()
    scene['generatorHash']=generator_hash()
    network=dict(sourceHash=scene['sourceHash'],revision=layout['revision'],roads=[dict(id=r['id'],width=r['width'],median=r.get('median',0),oneway=r.get('oneway',False),points=list(roads[r['id']].coords)) for r in layout['roads']],nodes=nodes,stops=layout.get('stops',[]),routes=layout.get('routes',{}),parking=layout.get('parking',[]),places=layout.get('places',[]))
    (out/'network.json').write_text(json.dumps(network,ensure_ascii=False,separators=(',',':')))
    (out/'scene.json').write_text(json.dumps(scene,separators=(',',':')))
    paint_triangles=[t for poly in polygons(paint) for t in triangles(poly)]
    (out/'surfaces.json').write_text(json.dumps(dict(revision=layout['revision'],sourceHash=scene['sourceHash'],generatorHash=scene['generatorHash'],surfaces=inventory,primitives=primitives,paintTriangles=paint_triangles),separators=(',',':')))
    print(json.dumps(dict(chunks=len(chunks),sourceTriangles=sum(len(c['triangles']) for c in chunks),primitives=len(primitives),terrain=columns,output=str(out))))
    return scene


def rail_height(rail,at):
    return float(np.interp(at,*zip(*rail.get('height',[[0,0],[1e6,0]]))))


def terrain_base(layout,x,z):
    if layout.get('cityPolygon'):
        city=Polygon(layout['cityPolygon'])
        points=shapely.points(x,z)
        shapely.prepare(city)
        outside=~shapely.contains_xy(city,x,z)
        distance=shapely.distance(points,city)
        return .4+outside*np.minimum(32,(distance/250)**1.5*10)*(0.8+.2*np.sin(x/170)*np.cos(z/140))
    return np.full_like(x,.4,dtype=float)


def terrain_columns(layout,surfaces,path):
    x1,z1,x2,z2=layout['bounds']
    nx,nz=math.ceil((x2-x1)/4),math.ceil((z2-z1)/4)
    xx,zz=np.meshgrid(x1+(np.arange(nx)+.5)*4,z1+(np.arange(nz)+.5)*4,indexing='ij')
    x,z=xx.ravel(),zz.ravel();height=terrain_base(layout,x,z);material=np.ones(len(x),dtype=np.uint8)
    points=shapely.points(x,z)
    river=Polygon(layout['river']) if layout.get('river') else Polygon()
    shapely.prepare(river)
    wet=shapely.contains_xy(river,x,z)
    shore=shapely.distance(points,river.boundary) if not river.is_empty else np.full(len(x),1e9)
    bank=(~wet)&(shore<24)
    height[bank]=-5+5.4*shore[bank]/24
    material[bank]=4
    height[wet]=-14-np.minimum(6,shore[wet]/20)
    material[wet]=4
    water=np.full(len(x),-1000.,dtype=float);water[wet]=-6
    for dirt in layout.get('dirt',[]):
        line=LineString(dirt['points']);distance=shapely.distance(points,line)
        inside=distance<dirt['width']/2+(1.2*np.sin(z/17)*np.cos(x/11))
        rut=.32*np.exp(-((distance-5.5)/2.1)**2)
        # Blend the cut into the surrounding hills instead of creating a
        # voxel cliff along the dirt road. The actual road stays almost level.
        blend=np.clip((distance-dirt['width']/2)/36,0,1)
        smooth=blend*blend*(3-2*blend)
        verge=distance<dirt['width']/2+36
        height[verge]=height[verge]*smooth[verge]+.04*(1-smooth[verge])
        height[inside]=.04-rut[inside]+.055*np.sin(z[inside]/8)
        material[inside]=2
        material[inside & (abs(distance-5.5)<1.4)]=3
    for hole in layout.get('potholes',[]):
        cx,cz=hole['center'];rr=((x-cx)**2+(z-cz)**2)/hole['radius']**2
        depth=hole['depth']*np.exp(-rr*2)
        height-=depth
        if hole.get('puddle'):
            puddle=(rr<.24)&(height<-.35)
            water[puddle]=-.3
            material[puddle]=3
    # Clip only under actual cover and only downward. Quay deck .8 naturally
    # covers .4 ground; it does not need a broad exposed excavation around it.
    for s in surfaces:
        if s['id']=='Paint':continue
        g=s['geometry']
        if g.is_empty:continue
        shapely.prepare(g)
        # Smooth Terrain interpolates between 4-stud voxels; testing only cell
        # centres inside the road leaves ridges at curved/crossing edges.
        # The apron remains hidden below the curb + ten-stud sidewalk.
        road=s['id']=='Asphalt'
        if road:g=buffer(g,layout.get('terrainRoadApron',6))
        mask=shapely.contains_xy(g,x,z)
        ceiling=s['top']-(layout.get('terrainRoadClearance',6) if road else .8)
        height[mask]=np.minimum(height[mask],ceiling)
        water[mask & (water>s['top']-1)]=-1000
    rawheight=np.clip(np.rint((height-2)*256),-32768,32767).astype('<i2')
    # Explicit liquid channel, including zeros on every dry voxel column.
    liquid=np.where(water>-999,np.clip(np.rint((water-2+32)*4),0,254),255).astype(np.uint8)
    packed=np.zeros(len(x),dtype=[('height','<i2'),('material','u1'),('water','u1')])
    packed['height'],packed['material'],packed['water']=rawheight,material,liquid
    path.write_bytes(packed.tobytes())
    return dict(nx=nx,nz=nz,min=[x1//4,-16,z1//4],max=[x1//4+nx,24,z1//4+nz],bytes=path.stat().st_size,waterColumns=int((liquid!=255).sum()))


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('layout',type=Path);p.add_argument('--output',type=Path,default=ROOT/'build/city-v2-authoring')
    a=p.parse_args();compile_layout(a.layout,a.output)
