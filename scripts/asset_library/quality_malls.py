# -*- coding: utf-8 -*-
"""Two original shopping formats, with shared retail fixtures and real entrances.

Layout metadata is exported from the same plan as the mesh. Runtime collision
walls and modular shelf positions therefore do not duplicate facade coordinates.
"""
import json
import math
from asset_library.quality_commercial import floor, interior, table, chair
from asset_library.quality_vehicles import loft
from asset_library.landmarks import curtain

PLANS = {
    'VolgaMall': dict(W=136, D=76, H=42, Doors=[[-44, 8], [9, 6], [48, 6]],
                     Shops=[dict(Brand='Magnolia', X=-37, Width=54), dict(Brand='Burger', X=9, Width=28), dict(Brand='Electronics', X=48, Width=32)],
                     Fixtures=[], Colliders=[]),
    'NeighborhoodMall': dict(W=96, D=48, H=23, Doors=[[-18, 6], [24, 6]],
                             Shops=[dict(Brand='Market', X=-24, Width=40), dict(Brand='Bakery', X=24, Width=40)],
                             Fixtures=[], Colliders=[]),
}


def fixture(plan, name, x, y):
    plan['Fixtures'].append(dict(Asset=name, Position=[x, 0, -y]))
    size, cy = {'RetailShelf': ([12, 5.4, 2.8], 2.7),
                'RetailFridge': ([24, 6.2, 2.5], 3.3),
                'RetailCheckout': ([6.8, 3.5, 3.1], 1.75),
                'RetailCart': ([1.7, 3.3, 2.5], 1.65)}[name]
    # Carts are decoration at the margin, rather than an invisible walking blocker.
    if name != 'RetailCart':
        plan['Colliders'].append(dict(Name=name, Position=[x, cy, -y], Size=size))


def merge(g, child, x, y):
    first = len(g.faces)
    g.mesh([(a+x, b+y, z) for a, b, z in child.vertices], child.faces, 'cream')
    g.materials[first:], g.smooth[first:] = child.materials, child.smooth


def storefront(g, w, d, doors):
    cuts = [-w/2+1]
    for x, width in doors:
        cuts.extend([x-width/2, x+width/2])
    cuts.append(w/2-1)
    for a, b in zip(cuts, cuts[1:]):
        if any(abs((a+b)/2-x) < width/2-.01 for x, width in doors):
            continue
        n = max(1, math.ceil((b-a)/7))
        for i in range(n):
            x = a+(i+.5)*(b-a)/n
            g.box((x, d/2+.1, 5.4), ((b-a)/n-.14, .12, 9.8), 'glassLight')
            g.box((a+i*(b-a)/n, d/2+.2, 5.5), (.18, .35, 10), 'silver')
        g.box((b, d/2+.2, 5.5), (.18, .35, 10), 'silver')
    for x, width in doors:
        for side in (-1, 1):
            g.box((x+side*(width/2-.1), d/2-1.5, 5.2), (.12, 3, 9.6), 'glassLight')
            g.tube((x+side*(width/2-.22), d/2-1, 3.5), (x+side*(width/2-.22), d/2-1, 5), .06, 'silver', 8)
    g.box((0, d/2+.1, 11.6), (w+1, 1.2, 1), 'dark')
    g.box((0, d/2+1.2, 12.3), (w+2, 4, .3), 'silver')


def mall(Geometry, name):
    p = PLANS[name]
    w, d, h = p['W'], p['D'], p['H']
    small = name == 'NeighborhoodMall'
    g = Geometry()
    floor(g, w-1, d-1)
    # A hollow ground floor and a separate opaque upper/service volume.
    for side in (-1, 1):
        g.box((side*(w/2-.5), 0, h/2), (1, d, h), 'brickLight' if small else 'ivoryStone')
        g.box((side*(w/2+.03), -d*.15, h*.55), (.12, d*.55, h*.35), 'panelDark')
    g.box((0, -d/2+.5, h/2), (w, 1, h), 'brickLight' if small else 'panelDark')
    g.box((0, 0, 12), (w, d, .35), 'cream')
    g.box((0, 0, h), (w+1, d+1, .65), 'roof')
    storefront(g, w, d, p['Doors'])
    if not small:
        # Deliberate rhythm of deep porcelain/terracotta cassettes, a taller central
        # glazed lantern and folded corner returns; not one uniform glass box.
        for col in range(12):
            x = -w/2+(col+.5)*w/12
            if abs(x-9) < 14:
                continue
            for row in range(3):
                mat = 'terracotta' if (col+row*2)%7 == 0 else 'ivoryStone'
                g.box((x, d/2-.1, 17+row*8), (w/12-.45, 1.1, 7.5), mat)
                if row == 1:
                    g.box((x, d/2+.5, 24.7), (w/12-1.1, .16, 2.4), 'glass')
        curtain(g, (23, d/2+.8), (-5, d/2+.8), 13, 47, 5, 4)
        g.mesh([(-7, d/2-10, h), (25, d/2-10, h), (25, d/2+2, h), (-7, d/2+2, h),
                (9, d/2-10, 51), (9, d/2+2, 51)],
               [(0,1,4),(2,3,5),(0,4,5,3),(1,2,5,4)], 'roof')
        for x in (-47, -18, 36, 61):
            g.box((x, -12, h+1.8), (10, 7, 3.2), 'metal')
            for i in range(4):
                g.box((x-3+i*2, -8.4, h+1.8), (.4, .1, 1.9), 'dark')
        market = Geometry()
        interior(market, 'Market', 52, 60, modular=True, floor_enabled=False)
        merge(g, market, -37, 5)
        p['Colliders'].append(dict(Name='MarketBackWall', Position=[-37,5.8,24.8], Size=[52,11.5,.6]))
        for x in (-62.8, -11.2):
            p['Colliders'].append(dict(Name='MarketSideWall', Position=[x,5.8,-5], Size=[.6,11.5,60]))
        for x in (-53, -37, -21):
            for y in (-10, 7):
                fixture(p, 'RetailShelf', x, y)
        fixture(p, 'RetailFridge', -37, -22)
        fixture(p, 'RetailCheckout', -19, 29)
        fixture(p, 'RetailCart', -60, 40)
        fixture(p, 'RetailCart', -58, 40)
        # Bistro occupies the central bay; an original electronics showroom the east bay.
        g.box((9, 16, 1.8), (23, 3.2, 3.1), 'terracotta')
        g.box((9, 16, 3.5), (23.5, 3.5, .25), 'stone')
        p['Colliders'].append(dict(Name='BistroCounter', Position=[9,1.8,-16], Size=[23.5,3.6,3.5]))
        for x in (3, 16):
            table(g, x, 29)
            chair(g, x, 32)
            chair(g, x, 26, math.pi)
        for y in (10, 24):
            g.box((48, y, 2.4), (24, 4, .25), 'wood')
            for x in (39, 45, 51, 57):
                g.box((x, y, 3.4), (2.8, .22, 1.8), 'dark')
                g.box((x, y+.13, 3.4), (2.5, .025, 1.5), 'glassLight')
                g.tube((x, y, 2.6), (x, y, 2.9), .1, 'silver', 8)
            p['Colliders'].append(dict(Name='ElectronicsTable', Position=[48,2.4,-y], Size=[24,.3,4]))
    else:
        # Low district shopping arcade: warm brick, segmented eaves, a pitched roof lantern.
        g.box((0, d/2+.5, 16.5), (w+1, 1.6, 7), 'brickLight')
        for x in range(-42, 43, 7):
            g.box((x, d/2+1.35, 18.2), (5.7, .15, 2.5), 'glass')
        g.mesh([(-20,-15,h),(20,-15,h),(20,14,h),(-20,14,h),(0,-15,h+9),(0,14,h+9)],
               [(0,1,4),(2,3,5),(0,4,5,3),(1,2,5,4)], 'roof')
        curtain(g, (18, 14.2), (-18, 14.2), h+.5, h+6.5, 6, 1)
        g.box((0, 0, 5.8), (.8, d, 11.5), 'cream')
        p['Colliders'].append(dict(Name='TenantDivider', Position=[0,5.8,0], Size=[.8,11.5,d]))
        fixture(p, 'RetailShelf', -30, 0)
        fixture(p, 'RetailFridge', -24, -17)
        fixture(p, 'RetailCheckout', -9, 15)
        fixture(p, 'RetailCart', -42, 25)
        # Bakery with a glazed counter, trays and individually shaped bread loaves.
        g.box((22, 4, 1.6), (27, 3.4, 2.6), 'wood')
        g.box((22, 4, 3.2), (27.5, 3.7, .18), 'stone')
        g.box((22, 5.7, 4.2), (26.5, .08, 1.8), 'glassLight')
        for i in range(8):
            x = 11+i*3.2
            g.box((x, 4, 3.35), (2.6, 2.5, .08), 'dark')
            for j in range(2):
                bread = Geometry()
                loft(bread, [(-.8,.1,.1,.05),(-.55,.2,.45,.28),(.55,.2,.45,.28),(.8,.1,.1,.05)], 'yellow', 10)
                merge(g, bread, x, 3.5+j)
                # Bread sits on the tray, rather than floating at the object origin.
                for k in range(len(g.vertices)-len(bread.vertices),len(g.vertices)):
                    a,b,z=g.vertices[k];g.vertices[k]=(a,b,z+3.5)
        p['Colliders'].append(dict(Name='BakeryCounter', Position=[22,2.3,-4], Size=[27.5,4.6,3.7]))
        for x in (16, 32):
            table(g, x, 16)
            chair(g, x, 19)
            chair(g, x, 13, math.pi)
    for x in (-w*.32, 0, w*.32):
        for y in (-d*.25, d*.25):
            g.box((x, y, 11.65), (8, 1.2, .1), 'lamp')
    return g.build(name)


def build(Geometry, root):
    objects = [mall(Geometry, name) for name in PLANS]
    data = json.dumps(PLANS, separators=(',', ':'))
    (root/'assets/plans/goal6-retail.json').write_text(json.dumps(PLANS,indent=2))
    (root/'src/server/world/RetailLayout.luau').write_text('--!strict\n\n-- Generated from the original Blender retail plan.\nreturn game:GetService("HttpService"):JSONDecode([==['+data+']==])\n')
    return objects
