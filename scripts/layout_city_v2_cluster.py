#!/usr/bin/env python3
"""Pack a closed newcomer block from uniformly scaled, audited art templates.

The accepted road layout/bake is untouched. This small opt-in layout owns only
the newcomer block, its local streets, courtyards and building entrances.
"""
import json
import math
from pathlib import Path
from shapely.geometry import box, Polygon
from shapely.ops import unary_union

ROOT = Path(__file__).resolve().parents[1]


def generate():
    art = json.loads((ROOT / 'assets/city-v2/cluster-art-templates.json').read_text())
    old = json.loads((ROOT / 'assets/city-v2/layout.json').read_text())
    sites, infill = [], []

    def building(name, template, width, front, yaw, title='', interactive=False, passage=False):
        meta = art[template]
        scale = width / meta['size'][0]
        depth = meta['size'][2] * scale
        height = meta['size'][1] * scale
        angle = math.radians(yaw)
        # Front points north in template space; interior extends behind it.
        center = [front[0]+math.sin(angle)*depth/2, 1.8,
                  front[1]+math.cos(angle)*depth/2]
        row = dict(id=name, template=template, center=center, size=[width,height,depth],
                   scale=scale, yaw=yaw, title=title, color=[220,214,195],
                   doorX=(meta.get('doorX',0)-meta['center'][0])*scale,
                   passage=passage, floors={'BlockC':5,'BlockG':8,'PanelHouse':9}.get(template,7))
        target = sites if interactive else infill
        target.append(row)
        return row

    # Four distinct sides, with portals in the west frontage for the courtyard.
    station = building('Station','StationHall',165,(-700,-640),180,'САМАРА · ВОКЗАЛ',True)
    building('Passport','BlockB',40,(-760,-620),-90,'ПАСПОРТНЫЙ СТОЛ',True)
    building('WestCorner','BlockF',40,(-760,-580),-90,'ЦВЕТЫ · ПОДАРКИ',passage=True)
    building('Bank','BlockC',40,(-640,-620),90,'БЕРЕГ · БАНК',True)
    building('PhoneShop','BlockF',40,(-640,-580),90,'ТЕХНОДВОР · ТЕЛЕФОНЫ',True)
    building('Depot','BlockF',55,(-732.5,-560),0,'ДУДО ПИЦЦА',True)
    building('SouthShop','BlockB',32.5,(-688.75,-560),0,'ПЕКАРНЯ')
    building('SouthCorner','BlockG',32.5,(-656.25,-560),0,'КНИГИ')

    # Outer street fronts connect the square to the existing S2 sidewalk.
    west, east = [], []
    for i, template in enumerate(['BlockC','BlockF','BlockB','BlockE','BlockG','BlockE']):
        west.append(building(f'West{i+1}',template,44,(-970 if i < 4 else -869,-722+i*44),90))
    for i, template in enumerate(['BlockF','BlockC','BlockE','BlockG','BlockF','BlockE']):
        east.append(building(f'East{i+1}',template,44,(-532,-722+i*44),-90))
    west_inner = max(row['center'][0]+row['size'][2]/2 for row in west[:4])
    west_south_inner = max(row['center'][0]+row['size'][2]/2 for row in west[4:])
    east_inner = min(row['center'][0]-row['size'][2]/2 for row in east)
    left = -782.5
    for i, template in enumerate(['BlockC','BlockE']):
        width = (left-west_inner)/2
        building(f'NorthWest{i+1}',template,width,(west_inner+width*(i+.5),-640),180)
    building('NorthEast','BlockB',east_inner+617.5,((-617.5+east_inner)/2,-640),180)
    x = -782.5
    for i,(template,width) in enumerate([('BlockF',60),('BlockE',60),('BlockA',45)]):
        building(f'NorthRear{i+1}',template,width,(x+width/2,-744),0)
        x += width
    building('SouthWest','PanelHouse',-760-west_south_inner,((west_south_inner-760)/2,-480),180)
    building('CourtHouse','BlockG',42,(-855,-623),0,'МАСТЕРСКАЯ')
    building('SouthEast','BlockF',east_inner+640,((-640+east_inner)/2,-480),180)

    def footprint(row):
        w,_,d=row['size'];x,_,z=row['center']
        if abs(row['yaw'])==90:w,d=d,w
        return box(x-w/2,z-d/2,x+w/2,z+d/2)
    surfaces=json.loads((ROOT/'assets/city-v2/roads-surfaces.json').read_text())['surfaces']
    accepted_roads=unary_union([Polygon(t)for surface in surfaces if surface['layer']=='Asphalt' for t in surface['triangles']])
    all_rows=sites+infill
    for i,a in enumerate(all_rows):
        for b in all_rows[i+1:]:
            area=footprint(a).intersection(footprint(b)).area
            assert area<.02, (a['id'],b['id'],area)
            if a['template']==b['template']:
                assert footprint(a).intersection(footprint(b)).length<.1, ('Identical adjacent facades',a['id'],b['id'])
    for row in all_rows:
        assert footprint(row).intersection(accepted_roads).area<.02, ('Accepted street/parking clearance',row['id'])
    boundary=box(-970,-744,-532,-480)
    occupied=unary_union([footprint(r) for r in all_rows]).intersection(boundary).area
    coverage=occupied/boundary.area
    assert coverage>=.60, coverage
    cluster=dict(sites=sites, infill=infill, square=[-700,-600,120,80],
                 block=[-970,-744,-532,-480], coverage=coverage,
                 spawn=[-700,1.9,-590],look=[-700,3,-640],
                 workParking=[-930,2.8,-540],workLook=[-930,2.8,-560],npcCount=4,
                 npcWaypoints=[[-746,2,-630],[-700,2,-630],[-650,2,-630],[-650,2,-569],[-700,2,-569],[-746,2,-569]],
                 streets=[[-1000,-772,-504,-756],[-520,-756,-504,-452],[-1000,-468,-520,-452],[-881,-574,-802,-568]],
                 gardens=[[-878,-540,-824,-513],[-608,-550,-590,-514]])
    # Disjoint rectangles are cheaper and have exact collision, unlike one
    # giant CSG paving box whose Box collision would fill road/plot cut-outs.
    envelope=box(-984,-774,-504,-452)
    roads=unary_union([box(*r) for r in cluster['streets']]).difference(unary_union([footprint(r) for r in all_rows])).difference(accepted_roads.buffer(.05,join_style=2))
    gardens=unary_union([box(*r) for r in cluster['gardens']]+[box(-724,-615,-710,-585),box(-678,-615,-664,-585)])
    gardens=gardens.difference(unary_union([footprint(r) for r in all_rows])).difference(roads)
    paving=envelope.difference(unary_union([footprint(r) for r in all_rows])).difference(roads).difference(gardens).difference(accepted_roads.buffer(4,join_style=2))

    def rectangles(geometry):
        polygons=list(geometry.geoms) if hasattr(geometry,'geoms') else [geometry]
        xs=set();zs=set()
        for polygon in polygons:
            for ring in [polygon.exterior,*polygon.interiors]:
                for x,z in ring.coords:xs.add(round(x,6));zs.add(round(z,6))
        xs=sorted(xs);zs=sorted(zs)
        cells={(i,j) for i in range(len(xs)-1) for j in range(len(zs)-1)
               if geometry.covers(box(xs[i]+.00001,zs[j]+.00001,xs[i+1]-.00001,zs[j+1]-.00001))}
        result=[]
        while cells:
            i,j=min(cells);right=i+1
            while (right,j)in cells:right+=1
            bottom=j+1
            while bottom<len(zs)-1 and all((x,bottom)in cells for x in range(i,right)):bottom+=1
            result.append([xs[i],zs[j],xs[right],zs[bottom]])
            for x in range(i,right):
                for z in range(j,bottom):cells.remove((x,z))
        return result
    cluster['pavingRects']=rectangles(paving)
    cluster['asphaltRects']=rectangles(roads)
    cluster['gardenRects']=rectangles(gardens)
    output=dict(revision='city-v2-cluster-r2-2026-11-02',bounds=old['bounds'],cluster=cluster)
    (ROOT/'assets/city-v2/cluster-layout.json').write_text(json.dumps(output,ensure_ascii=False,indent=2)+'\n')
    print(f'Block {boundary.area:.0f} stud²; buildings {occupied:.0f} stud² ({coverage:.1%}); {len(all_rows)} distinct placements; 0 footprint intersections')


if __name__=='__main__':
    generate()
