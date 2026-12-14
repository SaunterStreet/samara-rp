# -*- coding: utf-8 -*-
"""Original neighbourhood furniture, authored for Goal7. Units are game studs.

Visible rails/planters have matching simple runtime colliders. No purchased mesh,
borrowed texture, infinite scatter or animated vehicle simulation.
"""
from asset_library.quality_commercial import bevel


def fence(Geometry):
    g = Geometry()
    for x in (-6, 0, 6):
        g.box((x, 0, 1.8), (.22, .28, 3.6), 'dark')
        g.box((x, 0, 3.65), (.32, .38, .12), 'metal')
    for z in (.75, 1.9, 3.05):
        g.box((0, 0, z), (12, .18, .18), 'dark')
    for x in (-5, -4, -3, -2, -1, 1, 2, 3, 4, 5):
        g.box((x, 0, 1.9), (.1, .14, 2.3), 'dark')
    # Tiny bars are viewed at street scale; avoid bevel geometry on every picket.
    return bevel(g.build('GardenFence'), .025, 1, min_length=3.5)


def planter(Geometry):
    g = Geometry()
    for y in (-.95, .95):
        g.box((0, y, 1), (8, .28, 2), 'ivoryStone')
        g.box((0, y, 2.05), (8.2, .4, .18), 'stone')
    for x in (-3.85, 3.85):
        g.box((x, 0, 1), (.3, 1.8, 2), 'ivoryStone')
    g.box((0, 0, .15), (8, 2, .3), 'stone')
    g.box((0, 0, 1.85), (7.4, 1.5, .15), 'trunk')
    # Dense low planting has a readable silhouette without leaf cards/alpha layers.
    for x, height in ((-2.6, .75), (-1.3, 1.05), (0, .85), (1.3, 1.15), (2.6, .8)):
        g.tube((x, 0, 1.9), (x, 0, 1.9 + height), .72,
               'leaf' if x < 0 else 'leafDark', 7, top_radius=.38)
    return bevel(g.build('PlanterBarrier'), .045, 1)


def sports(Geometry):
    g = Geometry()
    for x, height in ((-5, 7), (-1, 7), (3, 5.2), (6, 5.2)):
        g.tube((x, 0, 0), (x, 0, height), .14, 'navy', 8)
        g.tube((x, 0, 0), (x, 0, .3), .24, 'dark', 8)
    g.tube((-5, 0, 7), (-1, 0, 7), .11, 'silver', 8)
    for z in (1, 2, 3, 4, 5):
        g.tube((3, 0, z), (6, 0, z), .09, 'silver', 8)
    # Parallel bars, one compact equipment family rather than repeated playgrounds.
    for y in (-2, 2):
        for x in (-3, 3):
            g.tube((x, y, 0), (x, y, 3.2), .12, 'navy', 8)
        g.tube((-3.4, y, 3.2), (3.4, y, 3.2), .12, 'silver', 8)
    return bevel(g.build('SportCourtKit'), .025, 1)


def shed(Geometry):
    g = Geometry()
    g.box((0, 0, 3.3), (8, 6, 6.6), 'wood')
    for y in (-3.06, 3.06):
        for x in range(-3, 4):
            g.box((x, y, 3.3), (.055, .1, 6.4), 'dark')
    g.mesh([(-4.3, -3.3, 6.5), (4.3, -3.3, 6.5), (4.3, 3.3, 6.5), (-4.3, 3.3, 6.5),
            (-4.3, 0, 8), (4.3, 0, 8)],
           [(0, 1, 5, 4), (3, 4, 5, 2), (0, 4, 3), (1, 2, 5), (0, 3, 2, 1)], 'roof')
    g.box((0, 3.12, 2.7), (3.4, .18, 5.4), 'olive')
    for z in (1, 4.5):
        g.box((0, 3.25, z), (3.3, .1, .15), 'dark')
    g.box((1.15, 3.3, 2.7), (.12, .15, .4), 'silver')
    return bevel(g.build('CourtyardShed'), .055, 1)


def build(Geometry):
    cap = Geometry()
    cap.tube((0, 0, 0), (0, 0, .48), .88, 'navy', 12, top_radius=.65)
    cap.box((0, .6, .06), (1.65, .95, .1), 'navy')
    cap.tube((0, 0, .47), (0, 0, .55), .12, 'dark', 8)
    bag = Geometry()
    bag.box((0, 0, -.45), (.8, .45, 1.15), 'cream')
    for side in (-1, 1):
        bag.tube((side * .22, 0, .12), (side * .22, 0, .5), .035, 'wood', 6)
    bag.tube((-.22, 0, .5), (.22, 0, .5), .035, 'wood', 6)
    bag.box((0, .24, -.45), (.48, .02, .6), 'olive')
    table = Geometry()
    # Outdoor concrete table tennis, not a new playable mechanic.
    table.box((0, 0, 3), (8, 4.5, .28), 'teal')
    for x in(-2.7,2.7):table.box((x,0,1.5),(.6,3.3,3),'stone')
    for y in(-2.12,2.12):table.box((0,y,3.16),(7.8,.07,.025),'white')
    table.box((0,0,3.16),(7.8,.07,.025),'white')
    table.box((0,0,3.55),(.08,4.6,.65),'silver')
    dry = Geometry()
    for x in(-4,4):
        dry.tube((x,0,0),(x,0,6.2),.12,'olive',8)
        dry.tube((x,-2,6.2),(x,2,6.2),.1,'olive',8)
    for y in(-1.8,-.6,.6,1.8):dry.tube((-4,y,6.2),(4,y,6.2),.025,'silver',5)
    dry.box((-1.3,-.6,4.8),(2.1,.035,2.8),'cream')
    dry.box((1.4,1.8,5.1),(1.7,.035,2.2),'teal')
    cabinet = Geometry()
    cabinet.box((0,0,.3),(3.4,2.2,.6),'stone')
    cabinet.box((0,0,2.4),(3,1.8,4.2),'metal')
    cabinet.box((0,1,2.5),(2.7,.12,3.8),'olive')
    cabinet.box((1.03,1.1,2.3),(.12,.14,.55),'silver')
    for z in(3.4,3.65,3.9):cabinet.box((0,1.1,z),(1.8,.06,.07),'dark')
    cabinet.box((0,0,4.62),(3.25,2.1,.2),'metal')
    return [fence(Geometry), planter(Geometry), sports(Geometry), shed(Geometry),
            bevel(cap.build('CitizenCap'), .025, 1), bevel(bag.build('CitizenBag'), .025, 1),
            bevel(table.build('YardPingPong'),.04,1),bevel(dry.build('DryingFrame'),.025,1),
            bevel(cabinet.build('UtilityCabinet'),.04,1)]
