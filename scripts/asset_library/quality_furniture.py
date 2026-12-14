# -*- coding: utf-8 -*-
"""Original low-cost street furniture with manufactured profiles and real UVs."""
import math
from asset_library.quality_commercial import bevel


def bench(g,x=0,y=0):
    for side in(-1,1):
        xx=x+side*3.7
        path=[(xx,y+1.0,.12),(xx,y-1.0,.12),(xx,y-.8,1.5),(xx,y+1.0,1.5),(xx,y+1.4,3.1)]
        for a,b in zip(path,path[1:]):g.tube(a,b,.1,'dark',8)
        g.tube((xx,y-.9,2.1),(xx,y+1.2,2.1),.07,'dark',8)
    for i in range(5):g.box((x,y-.85+i*.42,1.62),(8.4,.36,.16),'wood')
    for z in(2.2,2.6,3.0):g.box((x,y+1.23,z),(8.4,.14,.32),'wood')
    g.tube((x-3.7,y,1.2),(x+3.7,y,1.2),.08,'dark',8)


def bin(g,x,y):
    g.tube((x,y,.12),(x,y,2.7),.65,'dark',16)
    for i in range(10):
        a=i*math.tau/10
        g.box((x+math.cos(a)*.67,y+math.sin(a)*.67,1.25),(.14,.14,2.1),'wood')
    g.tube((x,y,2.7),(x,y,2.84),.77,'metal',16)
    g.tube((x,y,2.845),(x,y,2.86),.45,'rubber',16)


def court_set(Geometry):
    g=Geometry();bench(g);bin(g,5.7,0)
    return bevel(g.build('CourtyardSet'),.025,1,min_length=4)


def rack(Geometry):
    g=Geometry()
    for x in(-3,-1,1,3):
        points=[(x,-1,0),(x,-1,2.3)]
        points += [(x,math.cos(a)*1.0,2.3+math.sin(a)*.75)for a in [math.pi-i*math.pi/8 for i in range(9)]]
        points.append((x,1,0))
        for a,b in zip(points,points[1:]):
            if sum((u-v)**2for u,v in zip(a,b))>.0001:g.tube(a,b,.085,'silver',8)
        for y in(-1,1):g.box((x,y,.08),(.5,.5,.15),'dark')
    return g.build('CycleRack')


def kiosk(Geometry):
    g=Geometry()
    g.box((0,0,.3),(14,10,.6),'stone')
    # Opaque lower shell, real recessed service counter and folded sheet roof.
    g.box((0,0,2),(13.6,9.6,3.4),'plaster')
    g.box((0,-4.7,6),(13.6,.4,5.3),'wood')
    for side in(-1,1):
        g.box((side*6.6,0,6),(.4,9.6,5.3),'wood')
        g.box((side*6.85,-1,5.6),(.1,4.3,3.6),'glass')
        for y in(-3.2,1.2):g.box((side*6.96,y,5.6),(.14,.13,3.8),'silver')
    for x in(-5.2,5.2):g.box((x,4.6,5.9),(2.7,.35,5.6),'wood')
    g.box((0,4.6,5.8),(7.6,.12,4.2),'glass')
    g.box((0,5,3.75),(9.3,1.3,.3),'stone')
    g.box((0,4.9,8.5),(14.3,.5,1.2),'dark')
    g.mesh([(-7.6,-5.5,9),(7.6,-5.5,9),(7.6,6,9),(-7.6,6,9),(-7.6,-4.5,10.1),(7.6,-4.5,10.1)],[(0,1,5,4),(4,5,2,3),(0,4,3),(1,2,5),(3,2,1,0)],'roof')
    for x in(-5.5,5.5):g.tube((x,4.8,8.4),(x,6,8.9),.06,'silver',8)
    # Small original espresso machine and stacked paper cups behind the service glass.
    g.box((-1,3.4,4.4),(2.8,1.4,1.1),'silver')
    for x in(-1.7,-.3):g.tube((x,3.9,4.1),(x,4.2,4.1),.12,'dark',8)
    for i in range(3):g.tube((2,3.4,4+i*.13),(2,3.4,4.5+i*.13),.22,'cream',10,top_radius=.3)
    return bevel(g.build('Kiosk'),.035,1,min_length=4)


def poster(Geometry):
    g=Geometry()
    for x in(-2.8,2.8):g.tube((x,0,0),(x,0,8.5),.11,'dark',8)
    g.box((0,0,5.4),(6.4,.45,6.8),'dark')
    g.box((0,.25,5.4),(5.8,.06,6.2),'cream')
    for x in(-3.25,3.25):g.box((x,0,5.4),(.13,.6,7),'silver')
    return bevel(g.build('PosterStand'),.025,1,min_length=4)


def build(Geometry):
    return [court_set(Geometry),rack(Geometry),kiosk(Geometry),poster(Geometry)]
