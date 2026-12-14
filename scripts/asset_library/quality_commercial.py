# -*- coding: utf-8 -*-
"""Original modular shop architecture and detailed furniture, authored in Blender.

No borrowed logos, photographs, meshes or stock shelf textures. Coordinates use
the shared library convention: +Y is the street frontage, Z is vertical, studs.
"""
import math
import bpy
import bmesh
from mathutils import Vector


def bevel(obj, width=.035, segments=2, min_length=1.5):
    bpy.context.view_layer.objects.active = obj
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.normal_update()
    layer = bm.edges.layers.float.new('bevel_weight_edge')
    for edge in bm.edges:
        edge[layer] = 1 if len(edge.link_faces) == 2 and edge.calc_length() > min_length and edge.calc_face_angle() > 1.0 else 0
    bm.to_mesh(obj.data)
    bm.free()
    mod = obj.modifiers.new('Manufactured edge radii', 'BEVEL')
    mod.width, mod.segments, mod.limit_method = width, segments, 'WEIGHT'
    mod.angle_limit = .65
    bpy.ops.object.modifier_apply(modifier=mod.name)
    mod = obj.modifiers.new('Weighted architectural normals', 'WEIGHTED_NORMAL')
    mod.keep_sharp, mod.weight = True, 40
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj


def ring(g, center, radius, thickness, material, axis='Z', sides=20):
    x, y, z = center
    points = []
    for r in (radius, radius - thickness):
        for i in range(sides):
            a = i * math.tau / sides
            points.append((x + r * math.cos(a), y + r * math.sin(a), z) if axis == 'Z'
                          else (x, y + r * math.cos(a), z + r * math.sin(a)))
    g.mesh(points, [(i, (i + 1) % sides, (i + 1) % sides + sides, i + sides)
                    for i in range(sides)], material, True)


def chair(g, x, y, angle=0):
    # Bent steel sled frame and thin molded seat/back: recognizable at avatar scale.
    def t(p):
        u, v, z = p
        return (x + u * math.cos(angle) - v * math.sin(angle),
                y + u * math.sin(angle) + v * math.cos(angle), z)
    for s in (-1, 1):
        path = [(s * .62, .6, 2.75), (s * .62, .6, .25),
                (s * .62, -.7, .25), (s * .62, -.7, 1.65)]
        for a, b in zip(path, path[1:]):
            g.tube(t(a), t(b), .065, 'dark', 6)
    g.box((x, y, 1.7), (1.65, 1.7, .16), 'wood', angle)
    p = t((0, .65, 2.6))
    g.box(p, (1.65, .18, 1.3), 'teal', angle)


def table(g, x, y):
    g.box((x, y, 2.65), (3.6, 3.4, .22), 'wood')
    g.tube((x, y, .22), (x, y, 2.6), .18, 'dark', 10)
    g.box((x, y, .17), (1.9, 1.9, .18), 'dark')
    # Napkin holder and a small original menu tent.
    g.box((x + .8, y, 2.95), (.55, .45, .4), 'silver')
    g.box((x - .5, y, 3.0), (.65, .12, .55), 'terracotta', .15)


def carton(g, x, y, z, width=1.4):
    g.box((x, y, z), (width, width, .17), 'yellow')
    g.box((x, y, z + .1), (width + .03, width + .03, .08), 'cream')
    ring(g, (x, y, z + .15), width * .28, .055, 'terracotta', sides=12)


def pizza_oven(g, x, y):
    # Twin deck electric oven, visible mouths, controls, extraction hood and duct.
    for s in (-1, 1):
        g.box((x + s * 2.6, y, 1.1), (.2, 3.3, 2.0), 'silver')
    for z in (2.7, 4.0):
        g.box((x, y, z), (6.0, 3.4, 1.1), 'silver')
        g.box((x - .35, y + 1.72, z), (4.5, .1, .65), 'dark')
        g.box((x - .35, y + 1.79, z - .15), (4.3, .08, .13), 'lamp')
        g.tube((x - 2.3, y + 1.9, z), (x + 1.6, y + 1.9, z), .075, 'silver', 8)
        for dz in (-.18, .18):
            g.tube((x + 2.35, y + 1.72, z + dz), (x + 2.35, y + 1.85, z + dz), .13, 'dark', 10)
    g.mesh([(x - 3.8, y - 2.1, 6), (x + 3.8, y - 2.1, 6),
            (x + 3.8, y + 2.1, 6), (x - 3.8, y + 2.1, 6),
            (x - 2.3, y - 1.5, 7.2), (x + 2.3, y - 1.5, 7.2),
            (x + 2.3, y + 1.5, 7.2), (x - 2.3, y + 1.5, 7.2)],
           [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)], 'silver')
    g.tube((x, y, 7.1), (x, y, 10.0), .65, 'silver', 12)


def shelf(g, x, y, length=9, double=True):
    # Gondola has thin uprights, toe kick, shelves, shelf-edge labels and mixed goods.
    depth = 2.8 if double else 1.4
    g.box((x, y, .65), (length, depth, .6), 'panelDark')
    g.box((x, y, 3.1), (length, .16, 5.2), 'cream')
    for dx in (-length / 2, length / 2):
        g.box((x + dx, y, 3.2), (.13, .25, 5.4), 'silver')
    for z in (1.1, 2.35, 3.6, 4.85):
        g.box((x, y, z), (length, depth, .12), 'cream')
        for side in (-1, 1) if double else (1,):
            g.box((x, y + side * (depth / 2 - .03), z + .06), (length, .07, .2), 'white')
            for i in range(max(1, round(length / 1.1))):
                xx = x - length / 2 + .6 + i * 1.05
                mat = ('terracotta', 'teal', 'yellow', 'white', 'red')[(i + round(z)) % 5]
                yy = y + side * depth * .28
                if i % 3 == 0:
                    g.tube((xx, yy, z + .1), (xx, yy, z + .85), .22, mat, 8, .15)
                else:
                    g.box((xx, yy, z + .45), (.65, .62, .7), mat)
                    g.box((xx, yy + side * .32, z + .48), (.45, .02, .3), 'cream')
                g.box((xx, y + side * (depth / 2 + .02), z + .08), (.4, .02, .12), 'yellow')


def fridge(g, x, y, length=12):
    g.box((x, y - .95, 3.3), (length, .6, 6.2), 'dark')
    for z in (.3, 6.3):
        g.box((x, y, z), (length, 2.5, .2), 'dark')
    for side in (-1, 1):
        g.box((x + side * length / 2, y, 3.3), (.16, 2.5, 6.2), 'dark')
    for dx in range(-int(length / 2) + 2, int(length / 2), 3):
        xx = x + dx
        for z in (1.5, 2.8, 4.1, 5.4):
            g.box((xx, y + .6, z), (2.6, 1, .12), 'white')
            for a in (-.75, 0, .75):
                g.tube((xx + a, y + .5, z + .1), (xx + a, y + .5, z + .85), .2,
                       'white' if z < 4 else 'teal', 8, .14)
        g.box((xx, y + 1.3, 3.3), (2.8, .07, 5.7), 'glassLight')
        g.box((xx + 1.25, y + 1.4, 3.3), (.08, .12, 5.9), 'silver')
        g.tube((xx + 1, y + 1.5, 2.5), (xx + 1, y + 1.5, 4), .07, 'silver', 6)
        g.box((xx, y + 1.2, 6.2), (2.7, .1, .1), 'lamp')


def checkout(g, x, y):
    g.box((x, y, 1.7), (6.5, 2.9, 2.8), 'retailAccent')
    g.box((x, y, 3.2), (6.8, 3.1, .25), 'silver')
    g.box((x - 1.2, y, 3.35), (3.0, 2.6, .13), 'rubber')
    for dx in (-2.75, .4):
        g.tube((x + dx, y - 1.35, 3.4), (x + dx, y + 1.35, 3.4), .09, 'silver', 8)
    g.box((x + 1.8, y, 3.5), (.9, 1.3, .22), 'dark')
    g.box((x + 1.8, y - .6, 4.2), (1.5, .18, 1), 'dark')
    g.box((x + 1.8, y - .48, 4.2), (1.2, .03, .7), 'glassLight')
    g.box((x + 2.7, y + .9, 3.7), (.5, .7, .35), 'dark')


def cart(g, x, y):
    # Open basket wires and real wheels; deliberately bounded crossbars.
    for dx in (-.65, .65):
        for dy in (-.85, .85):
            g.tube((x + dx - .08, y + dy, .38), (x + dx + .08, y + dy, .38), .22, 'rubber', 10)
        g.tube((x + dx, y - .9, .7), (x + dx, y + 1.2, 3.2), .055, 'silver', 6)
    g.tube((x - .8, y + 1.2, 3.2), (x + .8, y + 1.2, 3.2), .08, 'teal', 8)
    for z in (1.4, 1.9, 2.4, 2.9):
        for dy in (-.85, .65):
            g.tube((x - .8, y + dy, z), (x + .8, y + dy, z), .025, 'silver', 5)
        for dx in (-.8, .8):
            g.tube((x + dx, y - .85, z), (x + dx, y + .65, z), .025, 'silver', 5)
    for dx in (-.8, -.4, 0, .4, .8):
        for dy in (-.85, .65):
            g.tube((x + dx, y + dy, 1.4), (x + dx, y + dy, 2.9), .025, 'silver', 5)


def floor(g, w, d):
    nx, ny = math.ceil(w / 8), math.ceil(d / 8)
    for i in range(nx):
        for j in range(ny):
            g.box((-w / 2 + (i + .5) * w / nx, -d / 2 + (j + .5) * d / ny, .26),
                  (w / nx, d / ny, .12), 'floorTile')


def interior(g, kind, w=58, d=26, modular=False, floor_enabled=True):
    if floor_enabled:
        floor(g, w, d)
    g.box((0, -d / 2 + .2, 5.5), (w, .4, 10.5), 'cream')
    for side in (-1, 1):
        g.box((side * (w / 2 - .2), 0, 5.5), (.4, d, 10.5), 'cream')
        g.box((side * (w / 2 - .45), 0, 1.5), (.15, d, 2.3), 'wood' if kind == 'Pizza' else 'retailAccent')
    g.box((0, 0, 10.7), (w, d, .3), 'white')
    for x in (-w * .3, 0, w * .3):
        for y in (-d * .25, d * .25):
            g.box((x, y, 10.35), (5, 1.3, .12), 'dark')
            g.box((x, y, 10.25), (4.7, 1.05, .06), 'lamp')
    if kind == 'Pizza':
        g.box((-8, -3, 1.9), (24, 3.0, 3.2), 'terracotta')
        g.box((-8, -3, 3.6), (24.4, 3.5, .22), 'stone')
        for x in (-18, -10, -2):
            g.box((x, -5, 7.5), (6, .22, 2.8), 'dark')
            g.box((x, -4.85, 7.5), (5.6, .04, 2.4), 'teal')
            g.tube((x, -3.4, 3.7), (x, -3.4, 4.2), .1, 'dark', 8)
            g.box((x, -3.25, 4.35), (1.4, .22, .9), 'dark')
        pizza_oven(g, -16, -10)
        g.box((-2, -10, 2.0), (12, 3.2, 3.5), 'silver')
        for x in (-6, -3, 0, 3):
            g.box((x, -9.6, 3.9), (1.3, .9, .22), 'dark')
        for i in range(4):
            carton(g, -12 + i * 2.2, -2.5, 3.85)
        for x, y in ((8, 5), (19, -3), (9, -8)):
            table(g, x, y)
            chair(g, x, y + 3.1)
            chair(g, x, y - 3.1, math.pi)
        g.box((-23, 7, 1.4), (3, 9, 1.8), 'teal')
        g.box((-24.1, 7, 2.6), (.7, 9, 2), 'teal')
        for i in range(3):
            carton(g, -4 + i * 1.5, -10, 4.0)
    else:
        if not modular:
            fridge(g, 0, -d / 2 + 2, min(w - 8, 24))
            for x in (-w * .27, w * .15):
                shelf(g, x, -2, min(12, w * .27))
            checkout(g, w / 2 - 6, d / 2 - 6)
        # Inclined produce trays and baskets near entry, clear central walkway.
        for y in (d / 2 - 4, d / 2 - 8):
            g.box((-w / 2 + 5, y, 1.7), (5.5, 2.9, 2.4), 'wood')
            for i in range(4):
                g.tube((-w / 2 + 3.3 + i, y, 2.8), (-w / 2 + 3.3 + i, y, 3.1), .38,
                       'red' if i % 2 else 'olive', 8, .27)
        for j in range(3):
            g.box((w / 2 - 3, d / 2 - 2, .65 + j * .2), (1.6, 1.15, .3), 'teal')
        if not modular:
            cart(g, -w / 2 + 2, d / 2 + 1)


def shop_house(Geometry, kind, window, balcony):
    g = Geometry()
    w, d, h = 62, 28, 30
    # Ground-floor void is genuine geometry, not a hidden solid with an open proxy.
    interior(g, kind, modular=kind != 'Pizza')
    g.box((0, 0, 20.8), (w, d, 19.6), 'warm')
    for z in (11, 20, 30):
        g.box((0, 0, z), (w + .8, d + .8, .5), 'cream')
    for side in (-1, 1):
        g.box((side * 30.6, 0, 5.5), (.8, d, 10.8), 'stone')
    door = 20 if kind == 'Pizza' else 0
    # Real shopfront mullions and glass panes; central opening has two parked leaves.
    cuts = [-29, -21, -13, -5, 3, 11, 17.2, 22.8, 29] if kind == 'Pizza' else [-29, -21, -13, -5, -2.8, 2.8, 5, 13, 21, 29]
    for a, b in zip(cuts, cuts[1:]):
        center = (a + b) / 2
        if abs(center - door) < 2.9:
            continue
        g.box((center, 14.12, 4.3), (b - a - .14, .1, 7.5), 'glassLight')
        g.box((center, 14.1, .5), (b - a, .5, .35), 'stone')
    for x in cuts:
        g.box((x, 14.2, 4.3), (.13, .3, 7.8), 'silver')
    # Open glass doors fold against returns: physical opening remains 5.6 studs.
    for side in (-1, 1):
        g.box((door + side * 2.75, 12.7, 4.3), (.1, 2.5, 7.5), 'glassLight')
        g.tube((door + side * 2.65, 13.1, 3.5), (door + side * 2.65, 13.1, 5.2), .06, 'silver', 8)
    # Different street identities: a pizzeria has warm timber pilasters and an
    # enamel fascia; the grocer gets pale cladding and a recessed entry canopy.
    if kind == 'Pizza':
        g.box((0, 14.3, 9), (59, .7, 2), 'wood')
        for x in (-28.5, -19, -9.5, 0, 10.5, 28.5):
            g.box((x, 14.55, 4.3), (.28, .45, 7.8), 'wood')
        g.box((20, 16, 8.4), (7.5, 4.0, .25), 'cream')
        for x in (17, 18.5, 20, 21.5, 23):
            g.box((x, 16, 8.55), (.4, 4.0, .08), 'terracotta')
    else:
        g.box((0, 14.3, 9), (59, .7, 2), 'cream')
        for x in (-28.5, 28.5):
            g.box((x, 14.5, 4.4), (.65, .6, 8.1), 'ivoryStone')
        g.box((0, 16, 8.1), (8.5, 4, .22), 'metal')
    g.box((0, 15.2, 10.5), (63, 3, .4), 'roof')
    # Upper floors use independent reveals and a measured window rhythm.
    for facing in (-1, 1):
        face = Geometry()
        for z in (13.6, 22.5):
            for i in range(8):
                x = -27 + i * 7.7
                window(face, x, 14.7, z, 4.0, 5.0)
        g.mesh([(x * facing, y * facing, z) for x, y, z in face.vertices], face.faces, 'warm')
        g.materials[-len(face.faces):], g.smooth[-len(face.faces):] = face.materials, face.smooth
    # Hipped standing-seam roof, eaves, gutters and two chimney pots.
    g.mesh([(-32, -15, h), (32, -15, h), (32, 15, h), (-32, 15, h),
            (-22, 0, h + 7.5), (22, 0, h + 7.5)],
           [(0, 1, 5, 4), (1, 2, 5), (2, 3, 4, 5), (3, 0, 4)], 'roof')
    for x in (-25, 25):
        g.box((x, -5, 34.8), (2.0, 2.2, 6), 'brick')
        g.box((x, -5, 38), (2.5, 2.7, .3), 'stone')
    for side in (-1, 1):
        g.tube((side * 30.4, 14.5, 1), (side * 30.4, 14.5, 30), .1, 'silver', 8)
    return bevel(g.build('PizzaShopHouse' if kind == 'Pizza' else 'MarketShopHouse'), .025, 1)


def build(Geometry, window, balcony, materials):
    # One additional material uses a true tiled floor cell in the shared atlas.
    if 'floorTile' not in materials:
        mat = materials['cream'].copy()
        mat.name = 'floorTile'
        mat['roblox_material'] = 'Concrete'
        materials['floorTile'] = mat
    if 'retailAccent' not in materials:
        mat = materials['white'].copy()
        mat.name = 'retailAccent'
        mat['tint_group'] = 'RetailAccent'
        materials['retailAccent'] = mat
    objects = [shop_house(Geometry, kind, window, balcony) for kind in ('Pizza', 'Market')]
    for name, fn in [('RetailShelf', lambda g: shelf(g, 0, 0, 12)),
                     ('RetailFridge', lambda g: fridge(g, 0, 0, 24)),
                     ('RetailCheckout', lambda g: checkout(g, 0, 0)),
                     ('RetailCart', lambda g: cart(g, 0, 0))]:
        g = Geometry()
        fn(g)
        objects.append(g.build(name))
    return objects

