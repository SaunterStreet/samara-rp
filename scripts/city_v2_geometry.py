"""Offline polygon construction. No Roblox services or player data."""
import math
import numpy as np
import shapely
from shapely.geometry import Polygon, MultiPolygon, GeometryCollection, LineString, Point, box
from shapely.ops import unary_union, triangulate

GRID = 1 / 512


def polygons(g):
    if g.is_empty:
        return []
    if isinstance(g, Polygon):
        return [g] if g.area > 1e-5 else []
    return [p for item in getattr(g,'geoms',[]) for p in polygons(item)]


def clean(g):
    return shapely.set_precision(shapely.make_valid(g), GRID)


def merge(items):
    values = [v for v in items if not v.is_empty]
    return clean(unary_union(values)) if values else GeometryCollection()


def buffer(g, width, **kw):
    return clean(g.buffer(width, resolution=5, **kw))


def smooth_path(points, fixed=(), radius=70):
    """Quadratic corner rounds, keeping actual topological junctions fixed."""
    pts = [np.array(p, dtype=float) for p in points]
    closed = np.linalg.norm(pts[0]-pts[-1]) < .01
    if closed:
        pts.pop()
    out = []
    for i, p in enumerate(pts):
        if (not closed and i in (0, len(pts)-1)) or any(np.linalg.norm(p-np.array(q)) < .02 for q in fixed):
            out.append(tuple(p)); continue
        a, b = pts[(i-1) % len(pts)], pts[(i+1) % len(pts)]
        da, db = np.linalg.norm(p-a), np.linalg.norm(b-p)
        if min(da, db) < .1:
            out.append(tuple(p)); continue
        amount = min(radius, da*.3, db*.3)
        u, v = p+(a-p)*amount/da, p+(b-p)*amount/db
        for t in (0, .25, .5, .75, 1):
            out.append(tuple((1-t)**2*u+2*t*(1-t)*p+t*t*v))
    if closed:
        out.append(out[0])
    return LineString(out)


def point_tangent(line, at):
    at = max(0, min(line.length, at))
    p = line.interpolate(at)
    a, b = line.interpolate(max(0, at-.5)), line.interpolate(min(line.length, at+.5))
    dx, dz = b.x-a.x, b.y-a.y
    length = math.hypot(dx, dz)
    return (p.x, p.y), (dx/length, dz/length)


def local_polygon(origin, tangent, coords):
    x, z = origin; dx, dz = tangent
    return clean(Polygon([(x+dx*u-dz*v, z+dz*u+dx*v) for u, v in coords]))


def dash_line(line, width=.6, dash=7, gap=7):
    strips = []
    for start in np.arange(0, line.length, dash+gap):
        from shapely.ops import substring
        part = substring(line, start, min(line.length, start+dash))
        if part.geom_type == 'LineString':
            strips.append(buffer(part, width/2, cap_style=2))
    return merge(strips)


def earclip(poly):
    points = list(poly.exterior.coords)[:-1]
    if not shapely.is_ccw(poly.exterior):
        points.reverse()
    def cross(a, b, c):
        return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
    def within(p, a, b, c):
        return min(cross(a,b,p), cross(b,c,p), cross(c,a,p)) >= -1e-8
    result = []
    while len(points) > 3:
        found = False
        for i, b in enumerate(points):
            a, c = points[i-1], points[(i+1) % len(points)]
            determinant = cross(a, b, c)
            if abs(determinant) < 1e-8:
                points.pop(i); found = True; break
            if determinant <= 0:
                continue
            if any(within(p, a, b, c) for j, p in enumerate(points) if j not in {i-1 if i else len(points)-1, i, (i+1) % len(points)}):
                continue
            result.append([a,b,c]); points.pop(i); found = True; break
        if not found:
            raise ValueError('Cannot triangulate simple polygon')
    if len(points) == 3 and abs(cross(*points)) > 1e-8:
        result.append(points)
    return result


def triangles(poly):
    # Keep intersection points at double precision. Snapping each Delaunay
    # fragment independently would create slivers along shared diagonal edges.
    poly = shapely.set_precision(poly,0)
    result = []
    # Delaunay cells are disjoint. Intersecting first preserves holes and every
    # boundary; a simple ear clip then handles each remaining concave fragment.
    for t in triangulate(poly):
        for piece in polygons(shapely.make_valid(t.intersection(poly))):
            if piece.interiors:
                # Rare, e.g. a tiny island wholly inside a Delaunay cell.
                for t2 in triangulate(piece):
                    for simple in polygons(shapely.make_valid(t2.intersection(piece))):
                        assert not simple.interiors
                        result.extend(earclip(simple))
            else:
                result.extend(earclip(piece))
    actual = sum(Polygon(t).area for t in result)
    assert abs(actual-poly.area) < max(.05, poly.area*1e-6), (actual, poly.area)
    return result


def build_surfaces(layout):
    raw = {r['id']:LineString(r['points']) for r in layout['roads']}
    nodes = []
    values = list(raw.values())
    for i, a in enumerate(values):
        for b in values[i+1:]:
            hit = a.intersection(b)
            if hit.geom_type == 'Point':
                nodes.append((hit.x,hit.y))
            elif hit.geom_type == 'MultiPoint':
                nodes.extend((p.x,p.y) for p in hit.geoms)
    nodes = list(dict.fromkeys((round(x,3),round(z,3)) for x,z in nodes))
    roads = {r['id']:smooth_path(r['points'],nodes,r.get('round',70)) for r in layout['roads']}
    # Junction coordinates belong to the finished curved axes, not to the
    # control polylines which preceded rounding.
    actual=[]
    values=list(roads.values())
    for i,a in enumerate(values):
        for b in values[i+1:]:
            hit=a.intersection(b)
            if hit.geom_type=='Point':actual.append((hit.x,hit.y))
            elif hit.geom_type=='MultiPoint':actual.extend((p.x,p.y) for p in hit.geoms)
    nodes=list(dict.fromkeys((round(x,5),round(z,5)) for x,z in actual))
    base = merge([buffer(roads[r['id']],r['width']/2,cap_style=2,join_style=1) for r in layout['roads']])
    pocket_shapes = []
    for p in layout.get('pockets',[]):
        road = next(r for r in layout['roads'] if r['id']==p['road'])
        point,tangent = point_tangent(roads[p['road']],p['at'])
        w,half,depth,taper = road['width']/2,p['length']/2,p['depth'],p['taper']
        coords=[(-half-taper,w),(-half,w+depth),(half,w+depth),(half+taper,w)]
        if p.get('side',1)<0: coords=[(u,-v) for u,v in coords]
        shape=local_polygon(point,tangent,coords)
        pocket_shapes.append(shape)
        p['boarding']=[point[0]-tangent[1]*(w+depth)*p.get('side',1),point[1]+tangent[0]*(w+depth)*p.get('side',1)]
    base=merge([base]+pocket_shapes)
    radius=layout.get('junctionRadius',24)
    masks=merge([buffer(Point(p),radius+65) for p in nodes])
    rounded=buffer(buffer(base,radius),-radius)
    paved=merge([base,clean(rounded.difference(base).intersection(masks))])
    # Parking footprints must be off through streets, not merely free of
    # coplanar surfaces after union. Access roads may end inside their own lot.
    through=merge([buffer(roads[r['id']],r['width']/2,cap_style=2,join_style=1) for r in layout['roads'] if not r['id'].endswith('Access')])
    through=merge([through,buffer(buffer(through,radius),-radius).difference(through).intersection(masks)])
    used=[]
    for lot in layout.get('parking',[]):
        x,z=lot['center'];w,d=lot['size'];footprint=box(x-w/2,z-d/2,x+w/2,z+d/2)
        assert footprint.intersection(through).area<.001, ('Parking on street',lot['id'])
        assert all(footprint.intersection(other).area<.001 for other in used), ('Parking overlap',lot['id'])
        used.append(footprint)
        sw,sd=lot.get('slot',[12,26]);aisle=lot.get('aisle',20)
        assert w>=math.ceil(lot.get('spaces',8)/2)*sw and d>=2*sd+aisle, ('Parking envelope',lot['id'])
    lots=[]
    for lot in layout.get('parking',[]):
        x,z=lot['center']; w,d=lot['size']
        lots.append(box(x-w/2,z-d/2,x+w/2,z+d/2))
        lots.append(buffer(LineString(lot['access']),10,cap_style=2,join_style=1))
    paved=merge([paved]+lots+[buffer(Point(p['center']),p['radius']) for p in layout.get('turningPads',[])])
    medians=[]
    for road in layout['roads']:
        if road.get('median',0):
            m=buffer(roads[road['id']],road['median']/2,cap_style=2)
            medians.append(clean(m.difference(buffer(masks,-25))))
    median=merge(medians)
    road=clean(paved.difference(median))
    curb=clean(buffer(paved,1,join_style=1).difference(paved))
    walk_masks=[]
    for definition in layout['roads']:
        width=definition.get('sidewalk',10)
        if width:
            # Lot/access verges inherit the city walk; the highway gets a
            # shoulder instead of an urban pavement.
            walk_masks.append(buffer(roads[definition['id']],definition['width']/2+1+width))
    walk_masks += [buffer(g,11) for g in lots]
    walk_masks += [buffer(g,11) for g in pocket_shapes]
    walks=merge(walk_masks)
    walk=clean(walks.difference(buffer(paved,1)))
    highway=merge([buffer(roads[r['id']],r['width']/2+1.1) for r in layout['roads'] if not r.get('sidewalk',10)])
    curb=clean(curb.difference(highway))
    shoulders=merge([buffer(roads[r['id']],r['width']/2+r.get('shoulder',0)).difference(paved) for r in layout['roads'] if r.get('shoulder')])
    walk=clean(walk.difference(shoulders))
    dirt_entries=merge([buffer(LineString(d['points']),d['width']/2) for d in layout.get('dirt',[])])
    curb=clean(curb.difference(dirt_entries))
    walk=clean(walk.difference(dirt_entries))
    quay_line=LineString(layout.get('quay',[[0,0],[1,0]]))
    quay=clean(buffer(quay_line,layout.get('quayWidth',16)/2,cap_style=2).difference(buffer(paved,11))) if layout.get('quay') else GeometryCollection()
    plaza=merge([Polygon(p['polygon'],p.get('holes',[])) for p in layout.get('plazas',[])])
    plaza=merge([plaza]+[buffer(LineString(p['points']),p.get('width',10)/2,cap_style=2) for p in layout.get('pedestrianPaths',[])])
    plaza=clean(plaza.difference(buffer(paved,1)).difference(quay))
    walk=merge([clean(walk.difference(quay)),plaza])
    # Markings are Decals on footprint-owned, full-depth road geometry. No thin
    # Part is laid on top of another road part, including at junctions.
    markings=[]
    setbacks={p:max(r['width']/2 for r in layout['roads'] if roads[r['id']].distance(Point(p))<.1)+radius+10 for p in nodes}
    no_mark=merge([buffer(Point(p),setbacks[p]+8) for p in nodes])
    for definition in layout['roads']:
        line=roads[definition['id']]
        if definition.get('median',0):
            for side in (-1,1):
                markings.append(dash_line(line.offset_curve(side*(definition['median']/2+15))))
        elif not definition.get('oneway'):
            markings.append(dash_line(line))
        else:
            # White arrows own their footprint just like every other Decal.
            for at in np.arange(70,line.length,110):
                point,tangent=point_tangent(line,float(at))
                markings.append(local_polygon(point,tangent,[(-6,-.45),(1,-.45),(1,-2.6),(6,0),(1,2.6),(1,.45),(-6,.45)]))
    paint=clean(merge(markings).difference(no_mark).intersection(road))
    markings=[]
    for node in nodes:
        for definition in layout['roads']:
            line=roads[definition['id']]
            if line.distance(Point(node))>.1: continue
            at=line.project(Point(node))
            for sign in (-1,1):
                setback=setbacks[node]
                if at+sign*(setback+60)<0 or at+sign*(setback+60)>line.length: continue
                point,tangent=point_tangent(line,at+sign*(setback+12))
                half=definition['width']/2
                for v in np.arange(-half+1,half,4):
                    markings.append(local_polygon(point,tangent,[(-4,v),(4,v),(4,min(v+1.5,half)),(-4,min(v+1.5,half))]))
                point,tangent=point_tangent(line,at+sign*(setback+26))
                a,b=sorted((0,-sign*half))
                markings.append(local_polygon(point,tangent,[(-.4,a),(.4,a),(.4,b),(-.4,b)]))
                # One legible forward arrow in each approaching lane. A0's
                # original four-stud median remains a physical refuge.
                if not definition.get('oneway'):
                    for lane in range(max(1,round((half-definition.get('median',0)/2)/15))):
                        v=-sign*(definition.get('median',0)/2+7.5+lane*15)
                        point,tangent=point_tangent(line,at+sign*(setback+55))
                        arrow=[(-6,-.5),(1,-.5),(1,-2.6),(6,0),(1,2.6),(1,.5),(-6,.5)]
                        markings.append(local_polygon(point,tangent,[(-sign*u,v+w) for u,w in arrow]))
    # Parking slots, 12x26, two rows and a 20 stud aisle.
    for lot in layout.get('parking',[]):
        x,z=lot['center']; count=math.ceil(lot.get('spaces',8)/2)
        sw,sd=lot.get('slot',[12,26]);aisle=lot.get('aisle',20)/2
        for i in range(count+1):
            xx=x+(i-count/2)*sw
            for side in (-1,1):
                markings.append(box(xx-.22,z+min(side*aisle,side*(aisle+sd)),xx+.22,z+max(side*aisle,side*(aisle+sd))))
    # Do not grid-snap after the final clip: independent rounding can put tiny
    # triangle slivers across a diagonal edge. The inset also guards mip bleed.
    paint=merge([paint,clean(merge(markings).intersection(road))]).intersection(road.buffer(-.25))
    asphalt=road
    surfaces=[dict(id='Asphalt',geometry=asphalt,top=0,depth=3,material='Asphalt',variant='SamaraAsphaltB2',color=[255,255,255],decal='wear'),
              dict(id='PaintMask',geometry=paint,top=0,authoringOnly=True),
              dict(id='Curb',geometry=curb,top=.8,depth=3,material='Concrete',color=[73,78,80]),
              dict(id='Paving',geometry=walk,top=.8,depth=3,material='Concrete',variant='SamaraPavingB2',color=[255,255,255]),
              dict(id='Median',geometry=median,top=.8,depth=3.8,material='Concrete',color=[119,132,102]),
              dict(id='Shoulder',geometry=clean(shoulders.difference(curb)),top=-.08,depth=3,material='Pebble',color=[135,131,119]),
              dict(id='Quay',geometry=quay,top=.8,depth=5,material='Concrete',variant='SamaraPavingB2',color=[225,222,207])]
    return surfaces,roads,nodes
