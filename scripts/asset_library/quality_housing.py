# -*- coding: utf-8 -*-
"""Six original Russian residential families, sharing a compact urban footprint.

Architecture changes silhouette, roofline, structural rhythm and entrance treatment.
Only PanelFive has a traversable, modeled public entrance; apartments are closed.
"""
import math
from asset_library.quality_commercial import bevel

FAMILIES = {
    'PanelFive': (5, 8.4, 'panel', False),
    'PanelNine': (9, 8.2, 'panelDark', False),
    'BrickCourt': (5, 8.8, 'brick', False),
    'ModernCourt': (6, 8.8, 'plaster', False),
    'HistoricCourt': (3, 9.5, 'warm', True),
    'PrivateDuplex': (2, 8.2, 'plaster', True),
}


def opening(g, x, y, z, width=4.0, height=4.7, historic=False):
    # Recessed dark reveal, inset glazing, two jambs and a projecting sill.
    g.box((x, y-.13, z+height/2), (width+.35, .14, height+.28), 'dark')
    g.box((x, y-.02, z+height/2), (width, .06, height), 'glassLight')
    for dx in (-width/2-.08, width/2+.08):
        g.box((x+dx, y+.06, z+height/2), (.16, .2, height+.4), 'cream')
    g.box((x, y+.13, z-.08), (width+.7, .7, .17), 'cream')
    g.box((x, y+.05, z+height), (width+.5, .22, .2), 'cream')
    g.box((x-.25, y+.04, z+height/2), (.11, .13, height), 'cream')
    if historic:
        g.box((x, y+.2, z+height+.45), (width+.95, .45, .22), 'cream')
        for dx in (-width/2-.23,width/2+.23):
            g.box((x+dx,y+.11,z+height/2),(.22,.35,height+.7),'cream')


def balcony(g,x,y,z,modern=False):
    g.box((x,y+.9,z),(5.9,2.2,.24),'panel')
    g.box((x,y+1.95,z+1.45),(5.7,.13,2.6),'glass' if modern else 'panelDark')
    for dx in(-2.85,2.85):
        g.box((x+dx,y+.95,z+1.4),(.15,2.0,2.7),'cream')
    g.box((x,y+2,z+2.85),(5.95,.16,.12),'silver')
    if not modern:
        for dx in(-1.8,-.6,.6,1.8):
            g.box((x+dx,y+2,z+1.4),(.07,.09,2.7),'silver')


def house(Geometry, name):
    floors,pitch,wall,pitched=FAMILIES[name]
    g=Geometry();w,d=62,28;top=1+floors*pitch
    accessible=name=='PanelFive'
    if accessible:
        # True eight-stud corridor connecting both elevations at x=-11.78.
        for lo,hi in((-31,-15.78),(-7.78,31)):
            g.box(((lo+hi)/2,0,4.9),(hi-lo,d,9.4),wall)
        g.box((0,0,(top+9.6)/2),(w,d,top-9.6),wall)
        g.box((-11.78,0,.13),(8,28,.26),'floorTile')
        g.box((-11.78,0,9.45),(8,28,.22),'cream')
        # Mailboxes, meter cabinet, tiled skirting, apartment doors and radiator.
        for row in range(2):
            for col in range(4):
                g.box((-15.55,-6+col*1.25,4+row*.85),(.18,1.08,.65),'metal')
                g.box((-15.43,-6+col*1.25,4.05+row*.85),(.04,.65,.05),'dark')
        for y in(-8,7):
            g.box((-7.91,y,3.6),(.08,3.4,6.5),'wood')
            g.box((-8.02,y-1.2,3.3),(.15,.18,.14),'silver')
        for y in(-10,0,10):
            g.box((-11.78,y,9.25),(2.5,.6,.12),'lamp')
        g.box((-15.5,8,2),(.4,5,2.5),'cream')
    else:
        g.box((0,0,(top+1)/2),(w,d,top-1),wall)
    g.box((0,0,.5),(w+.4,d+.4,1),'stone') if not accessible else None
    # Segmentation follows each architectural system; it is not a skin on one box.
    for facing in(-1,1):
        f=Geometry(); y=d/2+.16
        for row in range(floors):
            z=1+row*pitch
            if name.startswith('Panel'):
                f.box((0,y-.07,z+.15),(w,.09,.1),'stone')
                for x in(-23.25,-15.5,-7.75,0,7.75,15.5,23.25):
                    f.box((x,y-.06,z+pitch/2),(.08,.08,pitch-.2),'stone')
            for col in range(8):
                x=-27.125+col*7.75
                if row==0 and col in(2,5):
                    continue
                opening(f,x,y,z+2,4.15,4.5,pitched and name!='PrivateDuplex')
                if row>0 and col in(1,6) and name in('PanelFive','BrickCourt','ModernCourt','HistoricCourt'):
                    balcony(f,x,y,z+.4,name=='ModernCourt')
            if name=='PanelNine':
                # Deep vertical balcony banks contrast with the flat panel grid.
                for x in(-19.4,19.4):
                    f.box((x,y+.9,z+pitch/2),(5.8,1.9,pitch-.35),'glass')
                    f.box((x,y+1.93,z+.15),(6,.15,.25),'cream')
                    for dx in(-2.9,0,2.9):
                        f.box((x+dx,y+1.94,z+pitch/2),(.12,.14,pitch),'cream')
        if name in('HistoricCourt','BrickCourt'):
            # Utility details observed on Russian residential references; routes
            # stay above the entrances, rather than crossing the walking volume.
            f.tube((-30,y+.45,9.4),(30,y+.45,9.4),.075,'yellow',6)
            f.tube((-30,y+.45,2),(-30,y+.45,9.4),.075,'yellow',6)
            for x,row in((-19.4,1),(19.4,2)):
                f.box((x+2,y+.6,2+row*pitch),(2.0,1.0,1.2),'cream')
                for z in(-.25,0,.25):
                    f.box((x+2,y+1.12,2+row*pitch+z),(1.6,.05,.05),'metal')
        for x in(-11.78,11.78):
            if accessible and facing*x<0:
                for dx in(-4.08,4.08):
                    f.box((x+dx,y+.13,4.8),(.2,.7,9.4),'cream')
                # Door leaves parked open against the side of the vestibule.
                f.box((x-3.8,y-1.5,4.2),(.15,3.3,7.8),'glass')
            else:
                f.box((x,y+.05,3.7),(3.5,.16,6.8),'dark')
                f.box((x,y+.2,4.1),(2.8,.1,5.5),'glass')
                f.box((x+1.15,y+.3,3.7),(.08,.18,.85),'silver')
            f.box((x,y+1.1,8.9),(8.8,3.1,.25),'roof')
            for dx in(-3.8,3.8):
                f.tube((x+dx,y+.2,7),(x+dx,y+1.7,8.75),.07,'metal',6)
            f.box((x+4.8,y+.2,6.7),(1.6,.13,1.25),'navy')
        g.mesh([(x*facing,y*facing,z) for x,y,z in f.vertices],f.faces,wall)
        g.materials[-len(f.faces):]=f.materials
        g.smooth[-len(f.faces):]=f.smooth
    for side in(-1,1):
        for row in range(floors):
            for y in(-6.5,6.5):
                z=3.2+row*pitch+2.2
                # Side elevations are visible down the cross streets. Recessed
                # reveals and sills replace flat blue rectangles on blind slabs.
                g.box((side*31.08,y,z),(.14,3.8,4.8),'dark')
                g.box((side*31.18,y,z),(.08,3.35,4.35),'glassLight')
                for dy in(-1.82,1.82):
                    g.box((side*31.25,y+dy,z),(.27,.17,4.85),'cream')
                g.box((side*31.35,y,z-2.35),(.65,4.1,.2),'cream')
                g.box((side*31.25,y,z),(.2,.12,4.4),'cream')
        if name=='PanelNine':
            # Distinct stair/service strip on the end elevation, with vents.
            g.box((side*31.15,0,top/2),(.3,3.6,top-2),'panelDark')
            for row in range(floors):
                g.box((side*31.35,0,4+row*pitch),(.12,1.8,1.15),'metal')
        if name=='BrickCourt':
            g.tube((side*31.6,-11,2),(side*31.6,-11,top),.1,'metal',6)
            for y in(-13,13):
                g.box((side*31.2,y,top/2),(.5,.7,top),'brickLight')
        if name=='ModernCourt':
            g.box((side*29.8,-9,top/2),(2.5,10,top),'brick')
        if name=='HistoricCourt':
            for z in(1,top-1):g.box((side*31.1,0,z),(.4,28.4,.45),'cream')
    if pitched:
        rise=6 if name=='PrivateDuplex' else 7.5
        # Closed hipped roof, ridge, projecting eaves and actual chimney stacks.
        g.mesh([(-32,-15,top),(32,-15,top),(32,15,top),(-32,15,top),(-23,0,top+rise),(23,0,top+rise)],
               [(0,1,5,4),(1,2,5),(2,3,4,5),(3,0,4),(3,2,1,0)],'roof')
        g.tube((-23,0,top+rise),(23,0,top+rise),.15,'metal',8)
        for x in(-22,22):g.box((x,-4,top+4),(1.6,1.8,7),'brick')
        if name=='PrivateDuplex':
            for x in(-19,19):
                g.box((x,6.8,top+1.5),(5,6,3.7),'plaster')
                g.mesh([(x-2.8,3,top+3.5),(x+2.8,3,top+3.5),(x+2.8,10,top+3.5),(x-2.8,10,top+3.5),(x,6.5,top+6)],[(0,1,4),(1,2,4),(2,3,4),(3,0,4)],'roof')
    else:
        g.box((0,0,top+.16),(63,29,.32),'roof')
        for y in(-14,14):g.box((0,y,top+.8),(62.5,.35,1.3),wall)
        g.box((-10,1,top+1.6),(8,7,3),'panelDark')
        g.box((-10,1,top+3.2),(8.5,7.5,.3),'roof')
        if name=='ModernCourt':
            g.box((21,-7,top+2),(17,13,3.5),'cream')
            g.box((21,-7,top+3.9),(17.5,13.5,.3),'roof')
        for x in(-30.5,30.5):g.tube((x,14.6,1),(x,14.6,top),.1,'metal',6)
    if name=='HistoricCourt':
        for z in(1,10.5,top-.6):g.box((0,0,z),(63.2,29.2,.45),'cream')
    return bevel(g.build(name),.035,1,min_length=8.5)


def build(Geometry):
    return [house(Geometry,name) for name in FAMILIES if name not in ("ModernCourt","PrivateDuplex")] + [modern_complex(Geometry),private_sector(Geometry)]


def modern_complex(Geometry):
    g=Geometry()
    # Three volumes with different depths and rooflines, a recessed stair core,
    # porcelain wings and a warm vertical screen, rather than a recolored panel slab.
    wings=[(-20,0,22,28,53.8,6),(20,-2,22,24,45,5),(0,-1,18,22,49.4,5)]
    for cx,cy,w,d,h,floors in wings:
        g.box((cx,cy,h/2),(w,d,h),'cream' if cx else 'panelDark')
        g.box((cx,cy,h+.2),(w+.5,d+.5,.4),'roof')
        for facing in(-1,1):
            face=Geometry();front=cy+facing*(d/2+.14)
            for row in range(floors):
                z=1+row*8.8
                if cx:
                    for col,dx in enumerate((-7.3,0,7.3)):
                        x=cx+dx
                        if row==0 and ((cx<0 and col==2)or(cx>0 and col==0)):continue
                        detail=Geometry();opening(detail,x,0,z+1.5,5.0,5.5)
                        face.mesh([(a,front+facing*b,c)for a,b,c in detail.vertices],detail.faces,'cream')
                        face.materials[-len(detail.faces):]=detail.materials
                        if row>0 and col==(0 if cx<0 else 2):
                            detail=Geometry();balcony(detail,x,0,z,True)
                            face.mesh([(a,front+facing*b,c)for a,b,c in detail.vertices],detail.faces,'cream')
                            face.materials[-len(detail.faces):]=detail.materials
                else:
                    face.box((0,front,z+4),(14,.12,7.3),'glass')
                    for x in(-7,0,7):face.box((x,front+facing*.12,z+4),(.14,.18,7.5),'silver')
                    face.box((0,front+facing*.08,z),(15,.2,.3),'silver')
            if cx:
                door=-11.78 if cx<0 else 11.78
                face.box((door,front,3.8),(3.7,.18,6.8),'dark')
                face.box((door,front+facing*.14,4),(3.1,.1,5.8),'glass')
                face.box((door,front+facing*1.4,8),(7,3.3,.24),'roof')
            first=len(g.faces);g.mesh(face.vertices,face.faces,'cream');g.materials[first:]=face.materials
        for x in(cx-w/2,cx+w/2):
            if abs(x)<20:continue
            for row in range(floors):
                for y in(-6,5):
                    g.box((x+(.1 if x>0 else -.1),cy+y,4.7+row*8.8),(.13,4.5,5.5),'glass')
            for y in(-d/2+cy,d/2+cy):g.box((x,y,h/2),(.4,.4,h),'stone')
    for x in(-8.6,8.6):
        for dx in(-.2,.2):g.box((x+dx,10.3,25),(.12,.35,48),'wood')
    g.box((-20,-3,55.2),(7,6,2.6),'cream')
    g.box((-20,-3,56.65),(7.5,6.5,.3),'roof')
    return bevel(g.build('ModernCourt'),.05,1,min_length=8.5)


def private_sector(Geometry):
    g=Geometry()
    # Two detached cottages with individual gables, porches, chimneys and fence.
    # Their front doors still meet the existing courtyard paths at x=+/-11.78.
    for side in(-1,1):
        cx=side*17;door=side*11.78;h=17.4
        g.box((cx,0,.35),(24.6,24.6,.7),'stone')
        g.box((cx,0,8.9),(24,24,17),'plaster')
        g.mesh([(cx-12.8,-13,h),(cx+12.8,-13,h),(cx+12.8,13,h),(cx-12.8,13,h),(cx,-13,h+6),(cx,13,h+6)],[(0,1,4),(3,5,2),(0,4,5,3),(1,2,5,4),(3,2,1,0)],'roof')
        for facing in(-1,1):
            for row in range(2):
                for dx in(-7.5,0,7.5):
                    x=cx+dx
                    if row==0 and abs(x-door)<3:continue
                    detail=Geometry();opening(detail,x,0,2+row*8.2,3.8,4.8)
                    first=len(g.faces);g.mesh([(a,facing*(12.2+b),c)for a,b,c in detail.vertices],detail.faces,'cream');g.materials[first:]=detail.materials
            y=facing*12.2
            g.box((door,y,3.7),(3.3,.22,6.4),'wood')
            g.box((door,y+facing*.18,4.5),(1.4,.1,2.3),'glass')
            g.box((door,y+facing*1.4,7.4),(7,3.5,.25),'roof')
            for dx in(-3.2,3.2):g.tube((door+dx,y+facing*2.6,.3),(door+dx,y+facing*2.6,7.2),.1,'wood',8)
            g.box((door,y+facing*1.5,.16),(7.2,3.5,.32),'stone')
            for z in(.8,8.6,17.1):g.box((cx,y,z),(24.5,.35,.24),'cream')
        for x in(cx-12.1,cx+12.1):
            for row in range(2):
                g.box((x,1,4.4+row*8.2),(.12,4.4,4.8),'glass')
        g.box((cx+6,-5,21.4),(1.8,2,8),'brick')
    for facing in(-1,1):
        for lo,hi in((-31,-14.6),(-8.9,8.9),(14.6,31)):
            g.box(((lo+hi)/2,facing*16,1.7),(hi-lo,.13,2.9),'wood')
            for x in(lo,hi):g.box((x,facing*16,1.8),(.3,.3,3.6),'cream')
            g.box(((lo+hi)/2,facing*16,3.2),(hi-lo+.3,.28,.18),'roof')
    return bevel(g.build('PrivateDuplex'),.04,1,min_length=8.5)
