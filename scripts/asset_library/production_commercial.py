# -*- coding: utf-8 -*-
"""Original commercial replacements with fixed storefront and fixture anchors.

Six assets replace quality_commercial.build; old helpers remain available for
other authoring modules. Blender +Y is the street, +Z is up. Only repository
geometry and the existing original atlas are used. Runtime owns readable signs,
collision, fixture placement and interactions; no duplicate runtime fixtures.
"""

import math
from mathutils import Vector

from asset_library.production_housing import _bay, _hip

NAMES = (
    "PizzaShopHouse",
    "MarketShopHouse",
    "RetailShelf",
    "RetailFridge",
    "RetailCheckout",
    "RetailCart",
)


def _append(g, detail, transform):
    start = len(g.faces)
    g.mesh([transform(*v) for v in detail.vertices], detail.faces, "cream")
    g.materials[start:] = detail.materials
    g.smooth[start:] = detail.smooth


def _extrude(g, outline, lo, hi, material, axis=1):
    n = len(outline)

    def point(a, b, depth):
        return (a, depth, b) if axis == 1 else (depth, a, b) if axis == 0 else (a, b, depth)

    verts = [point(a, b, depth) for depth in (lo, hi) for a, b in outline]
    faces = [tuple(reversed(range(n))), tuple(range(n, n * 2))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    g.mesh(verts, faces, material)


def _soft_box(g, pos, size, material, radius=0.1):
    x, y, z = pos
    w, d, h = size
    radius = min(radius, min(size) * 0.3)
    vertices = []
    for dz, inset in ((-h / 2, radius), (-h / 2 + radius, 0), (h / 2 - radius, 0), (h / 2, radius)):
        a, b = (w - inset) / 2, (d - inset) / 2
        r = min(radius, a * 0.3, b * 0.3)
        vertices += [
            (x + u, y + v, z + dz)
            for u, v in (
                (-a + r, -b),
                (a - r, -b),
                (a, -b + r),
                (a, b - r),
                (a - r, b),
                (-a + r, b),
                (-a, b - r),
                (-a, -b + r),
            )
        ]
    faces = [tuple(reversed(range(8))), tuple(range(24, 32))]
    for ring in range(3):
        for i in range(8):
            a, b = ring * 8 + i, ring * 8 + (i + 1) % 8
            faces.append((a, b, b + 8, a + 8))
    start = len(g.faces)
    g.mesh(vertices, faces, material, True)
    g.smooth[start] = g.smooth[start + 1] = False


def _tube_path(g, points, radius, material, segments=8, closed=False):
    points = list(map(Vector, points))
    vertices = []
    for i, p in enumerate(points):
        if closed:
            tangent = (points[(i + 1) % len(points)] - points[i - 1]).normalized()
        else:
            tangent = (points[min(i + 1, len(points) - 1)] - points[max(0, i - 1)]).normalized()
        u = tangent.cross(Vector((0, 0, 1)))
        if u.length < 0.01:
            u = tangent.cross(Vector((0, 1, 0)))
        u.normalize()
        v = tangent.cross(u).normalized()
        vertices += [
            tuple(
                p
                + radius
                * (u * math.cos(j * math.tau / segments) + v * math.sin(j * math.tau / segments))
            )
            for j in range(segments)
        ]
    faces = []
    for i in range(len(points) if closed else len(points) - 1):
        nxt = (i + 1) % len(points)
        for j in range(segments):
            k = (j + 1) % segments
            faces.append(
                (i * segments + j, i * segments + k, nxt * segments + k, nxt * segments + j)
            )
    if not closed:
        faces += [
            tuple(reversed(range(segments))),
            tuple(range((len(points) - 1) * segments, len(points) * segments)),
        ]
    g.mesh(vertices, faces, material, True)


def _bottle(g, x, y, z, color, height=0.8):
    profile = ((0, 0.17), (0.05, 0.21), (0.56, 0.21), (0.68, 0.12), (0.91, 0.105), (1, 0.105))
    n = 8
    vertices = [
        (x + r * math.cos(i * math.tau / n), y + r * math.sin(i * math.tau / n), z + h * height)
        for h, r in profile
        for i in range(n)
    ]
    faces = [tuple(reversed(range(n))), tuple(range((len(profile) - 1) * n, len(profile) * n))]
    faces += [
        (row * n + i, row * n + (i + 1) % n, (row + 1) * n + (i + 1) % n, (row + 1) * n + i)
        for row in range(len(profile) - 1)
        for i in range(n)
    ]
    g.mesh(vertices, faces, color, True)
    g.tube((x, y, z + height * 0.96), (x, y, z + height * 1.04), 0.115, "cream", 8)
    g.box((x, y + 0.205, z + height * 0.39), (0.24, 0.018, height * 0.28), "cream")


def _package(g, x, y, z, kind, facing=1):
    colors = ("terracotta", "teal", "yellow", "cream", "olive", "red")
    color = colors[kind % len(colors)]
    if kind % 6 in (0, 4):
        _bottle(g, x, y, z, color, 0.7 if kind % 6 == 0 else 0.82)
        return
    width, depth, height = (0.55, 0.55, 0.74) if kind % 6 != 3 else (0.65, 0.52, 0.57)
    g.box((x, y, z + height / 2), (width, depth, height), color)
    if kind % 6 in (1, 2):
        _extrude(
            g,
            [
                (x - width / 2, z + height),
                (x + width / 2, z + height),
                (x + width * 0.3, z + height + 0.12),
                (x - width * 0.3, z + height + 0.12),
            ],
            y - depth / 2,
            y + depth / 2,
            color,
        )
        g.box((x, y, z + height + 0.13), (width * 0.7, 0.07, 0.04), "cream")
    else:
        g.box((x, y, z + height + 0.025), (width + 0.025, depth + 0.025, 0.05), "cream")
    g.box(
        (x, y + facing * (depth / 2 + 0.012), z + height * 0.51),
        (width * 0.65, 0.018, height * 0.35),
        "cream",
    )
    # An original simple geometric product mark, not unreadable fake lettering.
    g.box(
        (x, y + facing * (depth / 2 + 0.026), z + height * 0.51),
        (width * 0.19, 0.01, height * 0.17),
        color,
    )


def shelf(Geometry):
    g = Geometry()
    for x in (-5.8, 0, 5.8):
        _soft_box(g, (x, 0, 3.05), (0.15, 0.28, 5.7), "silver", 0.04)
        for z in (1.5, 2.25, 3, 3.75, 4.5, 5.25):
            g.box((x, 0.151, z), (0.05, 0.025, 0.13), "dark")
    for x in (-2.9, 2.9):
        g.box((x, 0, 3.13), (5.65, 0.1, 5.25), "cream")
    _soft_box(g, (0, 0, 0.63), (12, 2.76, 0.56), "panelDark", 0.1)
    for z in (1.1, 2.35, 3.6, 4.85):
        _soft_box(g, (0, 0, z), (12, 2.76, 0.12), "cream", 0.03)
        for side in (-1, 1):
            g.box((0, side * 1.39, z + 0.05), (12, 0.06, 0.16), "silver")
            for x in (-5.8, 0, 5.8):
                _extrude(
                    g,
                    [(0, z - 0.04), (side * 1.22, z - 0.04), (0, z - 0.45)],
                    x - 0.04,
                    x + 0.04,
                    "metal",
                    0,
                )
            for i in range(10):
                x = -5.1 + i * 1.12
                _package(g, x, side * 0.84, z + 0.07, i + round(z * 2), side)
                g.box((x, side * 1.43, z + 0.06), (0.55, 0.025, 0.12), "cream")
                g.box((x + 0.15, side * 1.446, z + 0.06), (0.12, 0.01, 0.045), "dark")
    return g.build("RetailShelf")


def fridge(Geometry):
    g = Geometry()
    _soft_box(g, (0, -1.03, 3.3), (24, 0.44, 6.2), "dark", 0.08)
    for x in (-12, 12):
        _soft_box(g, (x, 0, 3.3), (0.16, 2.5, 6.2), "dark", 0.035)
    for z in (0.36, 6.25):
        _soft_box(g, (0, 0, z), (24, 2.5, 0.3), "dark", 0.05)
    g.box((0, 1.27, 0.67), (23.7, 0.07, 0.55), "metal")
    for i in range(24):
        g.box((-11.5 + i, 1.315, 0.67), (0.62, 0.025, 0.07), "dark")
    for cell in range(6):
        x = -10 + cell * 4
        for z in (1.1, 2.3, 3.5, 4.7):
            g.box((x, 0.14, z), (3.8, 2, 0.09), "cream")
            for i in range(4):
                _package(g, x - 1.3 + i * 0.86, 0.35, z + 0.055, cell + i + round(z))
            g.box((x, 1.13, z + 0.06), (3.7, 0.045, 0.12), "silver")
        g.box((x, 1.275, 3.51), (3.73, 0.065, 5.42), "glass")
        for dx in (-1.94, 1.94):
            _soft_box(g, (x + dx, 1.31, 3.5), (0.12, 0.18, 5.7), "silver", 0.03)
        g.box((x, 1.31, 6.25), (3.88, 0.18, 0.15), "silver")
        _tube_path(
            g,
            [
                (x + 1.60, 1.37, 2.7),
                (x + 1.60, 1.5, 2.82),
                (x + 1.60, 1.5, 4.1),
                (x + 1.60, 1.37, 4.22),
            ],
            0.055,
            "silver",
            6,
        )
        g.box((x, 0.95, 6.05), (3.4, 0.28, 0.06), "lamp")
    g.box((10.5, 1.32, 6.27), (1.8, 0.07, 0.19), "rubber")
    for x in (10.15, 10.65):
        for z in (6.22, 6.3):
            g.box((x, 1.365, z), (0.24, 0.015, 0.025), "yellow")
    return g.build("RetailFridge")


def checkout(Geometry):
    g = Geometry()
    _soft_box(g, (0, 0, 1.67), (6.5, 2.9, 2.7), "retailAccent", 0.2)
    _soft_box(g, (0, 0, 0.43), (6.65, 3, 0.25), "dark", 0.06)
    _soft_box(g, (0, 0, 3.18), (6.8, 3.1, 0.25), "silver", 0.07)
    g.box((-1.35, 0, 3.33), (3.1, 2.6, 0.12), "rubber")
    for x in (-2.83, 0.13):
        g.tube((x, -1.22, 3.42), (x, 1.22, 3.42), 0.08, "silver", 10)
    for x in (-2.25, -1.65, -1.05, -0.45):
        g.box((x, 0, 3.397), (0.025, 2.4, 0.012), "metal")
    _soft_box(g, (1.35, 0, 3.35), (1.2, 1.7, 0.16), "dark", 0.06)
    g.box((1.35, 0, 3.45), (0.84, 1.2, 0.045), "glass")
    g.box((1.35, 0, 3.48), (0.6, 0.035, 0.018), "red")
    g.tube((2.25, -0.65, 3.4), (2.25, -0.65, 4.0), 0.11, "metal", 8)
    _soft_box(g, (2.25, -0.6, 4.25), (1.5, 0.25, 0.9), "dark", 0.07)
    g.box((2.25, -0.44, 4.25), (1.25, 0.04, 0.65), "glassLight")
    _soft_box(g, (2.8, 0.87, 3.67), (0.65, 0.7, 0.37), "dark", 0.07)
    g.box((2.8, 1.24, 3.72), (0.44, 0.025, 0.18), "glassLight")
    g.box((2.8, 1.26, 3.51), (0.32, 0.06, 0.09), "cream")
    # A recessed bagging tray, with a raised protective edge rather than a box lid.
    g.box((2.65, -0.05, 3.32), (0.9, 2.55, 0.05), "dark")
    for y in (-1.3, 1.3):
        g.box((2.7, y, 3.45), (1, 0.07, 0.2), "silver")
    return g.build("RetailCheckout")


def cart(Geometry):
    g = Geometry()
    for x in (-0.64, 0.64):
        for y in (-0.83, 0.83):
            g.tube((x - 0.08, y, 0.39), (x + 0.08, y, 0.39), 0.22, "rubber", 12)
            g.tube((x - 0.092, y, 0.39), (x + 0.092, y, 0.39), 0.1, "silver", 10)
            for dx in (-0.12, 0.12):
                g.box((x + dx, y, 0.58), (0.05, 0.26, 0.4), "metal")
            g.tube((x, y, 0.67), (x, y, 0.84), 0.06, "silver", 6)
        _tube_path(
            g,
            [(x, -0.85, 0.78), (x, 0.63, 0.78), (x, 0.96, 1.05), (x, 1.18, 3.16)],
            0.05,
            "silver",
            8,
        )
    _tube_path(g, [(-0.76, 1.2, 3.2), (0.76, 1.2, 3.2)], 0.075, "retailAccent", 10)
    # Open tapered basket: every side and the bottom has its own real wire grid.
    for z, t in ((1.35, 0), (1.85, 0.33), (2.35, 0.66), (2.85, 1)):
        w, d = 1.22 + t * 0.38, 1.1 + t * 0.4
        y0, y1 = -0.85, 0.65
        _tube_path(
            g,
            [(-w / 2, y0, z), (w / 2, y0, z), (w / 2, y1, z), (-w / 2, y1, z)],
            0.024,
            "silver",
            6,
            True,
        )
    for i in range(7):
        t = i / 6
        for y in (-0.85, 0.65):
            _tube_path(
                g, [(-0.61 + 1.22 * t, y, 1.35), (-0.8 + 1.6 * t, y, 2.85)], 0.022, "silver", 5
            )
    for side in (-1, 1):
        # The end wires already belong to the front/rear grids. Do not put a
        # second coplanar tube over either corner: that creates black flicker.
        for i in range(1, 5):
            y = -0.85 + i * 1.5 / 5
            _tube_path(g, [(side * 0.61, y, 1.35), (side * 0.8, y, 2.85)], 0.022, "silver", 5)
    for x in (-0.48, -0.24, 0, 0.24, 0.48):
        g.tube((x, -0.85, 1.35), (x, 0.65, 1.35), 0.023, "silver", 5)
    for y in (-0.6, -0.3, 0, 0.3, 0.6):
        g.tube((-0.61, y, 1.35), (0.61, y, 1.35), 0.023, "silver", 5)
    return g.build("RetailCart")


def _floor(g):
    for col in range(8):
        for row in range(4):
            g.box(
                (-31 + (col + 0.5) * 7.75, -14 + (row + 0.5) * 7, 0.26),
                (7.75, 7, 0.12),
                "floorTile",
            )


def _arch_front(g, a, b, top=10.55):
    x = (a + b) / 2
    width = b - a - 1.15
    radius = width / 2
    bottom, crown = 0.68, 7.85
    spring = crown - radius
    y0, y1 = 13.15, 14
    for lo, hi in ((a, x - radius), (x + radius, b)):
        g.box(
            ((lo + hi) / 2, (y0 + y1) / 2, (top + 0.32) / 2),
            (hi - lo, y1 - y0, top - 0.32),
            "brick",
        )
    g.box((x, 13.7, 0.5), (width, 0.6, 0.36), "stone")
    outline = [(x - radius, bottom), (x + radius, bottom)]
    arc = [
        (x + math.cos(i * math.pi / 16) * radius, spring + math.sin(i * math.pi / 16) * radius)
        for i in range(17)
    ]
    outline += arc
    _extrude(g, outline, 13.28, 13.35, "glass")
    for left, right in zip(arc, arc[1:]):
        _extrude(g, [left, right, (right[0], top), (left[0], top)], y0, y1, "brick")
    for side in (-1, 1):
        g.box(
            (x + side * radius, 14.055, (bottom + spring) / 2),
            (0.14, 0.24, spring - bottom + 0.1),
            "wood",
        )
    for i in range(16):
        a0, a1 = i * math.pi / 16, (i + 1) * math.pi / 16
        points = [
            (x + math.cos(t) * r, spring + math.sin(t) * r)
            for r, t in (
                (radius - 0.07, a0),
                (radius - 0.07, a1),
                (radius + 0.07, a1),
                (radius + 0.07, a0),
            )
        ]
        _extrude(g, points, 13.96, 14.17, "wood")
    g.box((x, 13.47, (bottom + crown) / 2), (0.12, 0.15, crown - bottom), "wood")
    g.box((x, 13.47, 3.2), (width, 0.15, 0.12), "wood")
    g.box((x, 14.13, 0.63), (width + 0.25, 0.65, 0.16), "cream")


def _rect_front(g, a, b):
    x = (a + b) / 2
    for lo, hi in ((a, a + 0.38), (b - 0.38, b)):
        g.box(((lo + hi) / 2, 13.55, 5.44), (hi - lo, 0.9, 10.23), "cream")
    # Stop at the jambs instead of putting coplanar white faces over them.
    g.box((x, 13.58, 9.38), (b - a - 0.76, 0.84, 2.34), "cream")
    g.box((x, 13.52, 0.62), (b - a, 0.78, 0.6), "stone")
    g.box((x, 13.23, 4.6), (b - a - 0.8, 0.065, 7.26), "glass")
    for xx in (a + 0.35, b - 0.35):
        g.box((xx, 13.37, 4.6), (0.16, 0.24, 7.45), "dark")
    g.box((x, 13.37, 3.2), (b - a - 0.7, 0.24, 0.12), "dark")
    g.box((x, 13.37, 8.27), (b - a - 0.65, 0.24, 0.13), "dark")
    g.box((x, 14.05, 0.85), (b - a, 0.32, 0.15), "silver")


def _entry(g, door, pizza):
    for side in (-1, 1):
        g.box((door + side * 2.94, 13.65, 4.3), (0.25, 0.9, 7.8), "wood" if pizza else "dark")
        g.box((door + side * 2.9, 12.7, 4.3), (0.1, 2.5, 7.5), "glass")
        g.tube((door + side * 2.9, 13.1, 3.5), (door + side * 2.9, 13.1, 5.2), 0.055, "silver", 8)
    g.box((door, 13.58, 9.35), (5.6, 0.85, 2.4), "wood" if pizza else "cream")
    g.box((door, 13.1, 0.33), (5.6, 1.8, 0.02), "rubber")
    if pizza:
        for col in range(10):
            x0 = door - 3.75 + col * 0.75
            section = []
            for i in range(9):
                t = i / 8
                section.append((14 + t * 3.9, 8.65 - 0.55 * t - 0.25 * math.sin(t * math.pi / 2)))
            outline = section + [(y, z - 0.09) for y, z in reversed(section)]
            _extrude(g, outline, x0, x0 + 0.75, "terracotta" if col % 2 else "cream", 0)
        g.box((door, 17.95, 7.7), (7.5, 0.1, 0.35), "wood")
    else:
        g.box((door, 16, 8.35), (8.5, 4, 0.09), "glass")
        for x in (door - 4.18, door, door + 4.18):
            g.box((x, 16, 8.32), (0.12, 4, 0.17), "metal")
        for y in (14.04, 17.96):
            g.box((door, y, 8.32), (8.5, 0.08, 0.17), "metal")
    for dx in (-3.35, 3.35):
        g.tube((door + dx, 14.1, 6.9), (door + dx, 17.4, 8.13), 0.065, "metal", 6)


def _upper(g, Geometry, pizza):
    material = "brick" if pizza else "plaster"
    g.box((0, 0, 20.55), (60.3, 26 if pizza else 24.6, 19.1), material)
    for facing in (-1, 1):
        f = Geometry()
        cols = 6 if pizza else 7
        pitch = 62 / cols
        for row in range(2):
            z = 11.1 + row * 9.35
            for col in range(cols):
                a = -31 + col * pitch
                central = not pizza and col == 3
                _bay(
                    f,
                    a,
                    a + pitch,
                    13.5 if central else 14,
                    z,
                    9.35,
                    "panelDark" if central else material,
                    width=3.25 if central else 5.15 if pizza else 5.45,
                    height=6.15 if central else 5.25,
                    bottom=1.9,
                    decorated=pizza,
                    light=(row + col) % 5 == 2,
                )
        if pizza:
            for x in (-30.5, -10.33, 10.33, 30.5):
                f.box((x, 14.08, 20.55), (0.5, 0.36, 19.1), "brickLight")
            for z in (11.1, 20.45, 29.8, 30.2):
                f.box((0, 14.12, z), (62.7, 0.55, 0.28), "cream")
        else:
            for x in (-30.65, -4.48, 4.48, 30.65):
                f.box((x, 14.07, 20.55), (0.35, 0.35, 19.1), "cream")
            for z in (11.1, 20.45, 29.8):
                f.box((0, 14.05, z), (62.4, 0.35, 0.2), "cream")
        _append(g, f, lambda x, y, z, s=facing: (x, s * y, z))
    for side in (-1, 1):
        f = Geometry()
        for row in range(2):
            for a, b in ((-14, 0), (0, 14)):
                _bay(
                    f,
                    a,
                    b,
                    31,
                    11.1 + row * 9.35,
                    9.35,
                    material,
                    width=4.3,
                    height=5.25,
                    bottom=1.9,
                    decorated=pizza,
                )
        for z in (11.1, 29.8):
            f.box((0, 31.05, z), (28.5, 0.45, 0.3), "cream")
        _append(g, f, lambda x, y, z, s=side: (s * y, x, z))


def _service_roof(g, pizza):
    if pizza:
        _hip(g, 0, 0, 64, 30, 30.5, 7.0, ridge=22)
        for x in (-25, 25):
            g.box((x, -5, 34.8), (2, 2.2, 6), "brick")
            g.box((x, -5, 38), (2.5, 2.7, 0.3), "stone")
    else:
        g.box((0, 0, 30.45), (63.5, 29.4, 0.3), "roof")
        for y in (-14.3, 14.3):
            g.box((0, y, 31.05), (63, 0.3, 1.2), "cream")
            g.box((0, y, 31.7), (63.6, 0.65, 0.12), "metal")
        g.box((0, -1, 33.8), (16, 17, 6.5), "panelDark")
        for facing in (-1, 1):
            for x in (-4.8, 0, 4.8):
                g.box((x, -1 + facing * 8.62, 34.15), (3.8, 0.07, 4.6), "glass")
            g.box((0, -1 + facing * 8.7, 36.7), (16.5, 0.22, 0.25), "metal")
        g.box((0, -1, 37.13), (16.8, 17.8, 0.2), "roof")
        for x in (-23, 23):
            _soft_box(g, (x, -4, 31.6), (4.5, 4.6, 1.8), "metal", 0.2)
            for y in (-5.5, -4.5, -3.5, -2.5):
                g.box((x, y, 32.53), (3.5, 0.12, 0.06), "dark")
    for side in (-1, 1):
        x = side * 30.5
        g.tube((x, 14.65, 0.5), (x, 14.65, 30.4), 0.1, "metal", 8)
        g.tube((x, 14.65, 0.5), (x, 15.15, 0.35), 0.1, "metal", 8)
        for z in (4, 13, 23):
            g.box((x, 14.49, z), (0.35, 0.4, 0.15), "metal")
    g.tube((-31.5, 14.65, 30.5), (31.5, 14.65, 30.5), 0.12, "metal", 8)


def _chair(g, x, y, backward=False):
    sign = -1 if backward else 1
    for dx in (-0.57, 0.57):
        _tube_path(
            g,
            [
                (x + dx, y + sign * 0.63, 2.3),
                (x + dx, y + sign * 0.67, 0.39),
                (x + dx, y - sign * 0.65, 0.39),
                (x + dx, y - sign * 0.68, 1.64),
            ],
            0.065,
            "metal",
            6,
        )
    _soft_box(g, (x, y, 1.75), (1.65, 1.55, 0.22), "wood", 0.14)
    _soft_box(g, (x, y + sign * 0.66, 2.73), (1.6, 0.18, 1.55), "wood", 0.09)
    g.box((x, y + sign * 0.55, 2.77), (1.22, 0.04, 0.83), "terracotta")


def _pizza_table(g, x, y):
    _soft_box(g, (x, y, 2.6), (3.6, 3.4, 0.25), "wood", 0.18)
    g.tube((x, y, 0.45), (x, y, 2.47), 0.13, "metal", 10)
    _soft_box(g, (x, y, 0.38), (1.9, 1.8, 0.12), "dark", 0.07)
    g.box((x + 0.8, y, 2.98), (0.44, 0.5, 0.55), "cream")
    g.box((x - 0.5, y, 2.92), (0.45, 0.16, 0.4), "terracotta")
    for dy in (-3.1, 3.1):
        _chair(g, x, y + dy, dy < 0)


def _oven(g, x, y):
    for dx in (-2.55, 2.55):
        g.box((x + dx, y, 0.97), (0.18, 2.9, 1.3), "silver")
    _soft_box(g, (x, y, 1.6), (5.8, 3.1, 0.25), "silver", 0.06)
    for z in (2.65, 4.0):
        g.box((x, y - 0.6, z), (6, 1.9, 1.12), "metal")
        g.box((x, y + 0.56, z - 0.49), (5.65, 0.6, 0.13), "dark")
        g.box((x, y + 0.56, z + 0.49), (5.65, 0.6, 0.13), "silver")
        for dx in (-2.8, 2.8):
            g.box((x + dx, y + 0.56, z), (0.18, 0.6, 1.1), "silver")
        g.box((x, y + 0.22, z), (5.55, 0.08, 0.9), "rubber")
        g.box((x, y + 0.78, z), (4.8, 0.055, 0.68), "glass")
        _tube_path(
            g,
            [
                (x - 1.8, y + 0.91, z - 0.2),
                (x - 1.8, y + 1.03, z - 0.12),
                (x + 1.8, y + 1.03, z - 0.12),
                (x + 1.8, y + 0.91, z - 0.2),
            ],
            0.07,
            "silver",
            8,
        )
        for dx in (2.25, 2.6):
            g.tube((x + dx, y + 0.85, z - 0.12), (x + dx, y + 0.94, z - 0.12), 0.105, "dark", 10)
    g.box((x, y, 5.25), (6.5, 3.4, 0.2), "silver")


def _pizza_interior(g):
    _soft_box(g, (-8, -3, 1.92), (24, 3, 3.15), "terracotta", 0.15)
    for x in (-17, -11, -5, 1):
        g.box((x, -1.44, 1.85), (0.08, 0.04, 2.5), "wood")
    _soft_box(g, (-8, -3, 3.6), (24.4, 3.5, 0.22), "stone", 0.08)
    for x in (-18, -10, -2):
        g.tube((x, -3.4, 3.7), (x, -3.4, 4.2), 0.1, "dark", 8)
        _soft_box(g, (x, -3.25, 4.35), (1.4, 0.22, 0.9), "dark", 0.07)
        g.box((x, -3.10, 4.35), (1.1, 0.035, 0.65), "glassLight")
    _oven(g, -16, -10)
    _soft_box(g, (-2, -10, 2.0), (12, 3.2, 3.5), "silver", 0.12)
    for x in (-6, -3, 0, 3):
        g.box((x, -9.6, 3.87), (1.6, 0.95, 0.14), "dark")
        for i in range(3):
            g.tube(
                (x - 0.5 + i * 0.5, -9.6, 3.97),
                (x - 0.5 + i * 0.5, -9.6, 4.08),
                0.16,
                "red" if i % 2 else "olive",
                8,
            )
    # A real extraction canopy belongs above the kitchen, clear of menu boards.
    _soft_box(g, (-13, -10.1, 8.3), (12.5, 4.5, 0.5), "metal", 0.15)
    g.box((-13, -10.1, 9.35), (5.5, 2.3, 1.7), "silver")
    for x in (-17, -15, -13, -11, -9):
        g.box((x, -7.82, 8.32), (0.6, 0.04, 0.18), "dark")
    for x, y in ((8, 5), (19, -3), (9, -8)):
        _pizza_table(g, x, y)
    _soft_box(g, (-23, 7, 1.5), (3, 9, 1.8), "terracotta", 0.17)
    _soft_box(g, (-24.1, 7, 2.7), (0.7, 9, 2.05), "wood", 0.12)
    for y in (4, 7, 10):
        g.box((-22.94, y, 2.45), (2.6, 0.07, 0.05), "cream")
    for x in (-12, -9.6, -7.2, -4.8):
        g.box((x, -2.6, 3.82), (1.8, 1.55, 0.18), "cream")
        g.box((x, -2.6, 3.93), (1.75, 1.5, 0.07), "terracotta")
    # Mounted rail for the existing three SurfaceGui menu boards, no duplicates.
    g.box((-10, -5, 8.9), (25, 0.12, 0.12), "metal")
    for x in (-18, -10, -2):
        g.tube((x, -5, 8.9), (x, -5, 10.5), 0.045, "metal", 6)


def _market_interior(g):
    for y in (9, 5):
        _soft_box(g, (-24, y, 1.65), (5.5, 2.9, 2.4), "wood", 0.12)
        for x in (-25.7, -24.6, -23.5, -22.4):
            g.box((x, y, 2.89), (0.91, 2.55, 0.12), "dark")
            for dy in (-0.72, 0, 0.72):
                g.tube(
                    (x, y + dy, 2.96),
                    (x, y + dy, 3.24),
                    0.24,
                    "red" if round(x + dy) % 2 else "olive",
                    10,
                    0.17,
                )
    for i in range(3):
        z = 0.65 + i * 0.2
        g.box((26, 11, z), (1.6, 1.15, 0.12), "retailAccent")
        for side in (-1, 1):
            g.box((26 + side * 0.75, 11, z + 0.16), (0.1, 1.15, 0.28), "retailAccent")


def house(Geometry, pizza):
    g = Geometry()
    _floor(g)
    g.box((0, -13.6, 5.46), (62, 0.8, 10.28), "cream")
    for side in (-1, 1):
        g.box((side * 30.5, 0, 5.46), (1, 28, 10.28), "cream")
        g.box((side * 29.94, 0, 1.45), (0.1, 27, 2.2), "wood" if pizza else "retailAccent")
        # A finished ground-floor end elevation, kept outside the existing
        # physical wall and clear of all interior/navigation coordinates.
        g.box((side * 31.08, 0, 5.46), (0.16, 27.9, 10.28), "brick" if pizza else "plaster")
        g.box((side * 31.19, 0, 0.75), (0.12, 28, 0.86), "stone")
        for y in (-8, 0, 8):
            g.box((side * 31.2, y, 3.7), (0.12, 3.5, 1.55), "dark")
            for z in (3.12, 3.42, 3.72, 4.02, 4.32):
                g.box((side * 31.3, y, z), (0.07, 3.25, 0.08), "metal")
        if pizza:
            for y in (-13.6, -4.5, 4.5, 13.6):
                g.box((side * 31.2, y, 5.6), (0.16, 0.4, 9.7), "brickLight")
    # The closed back/service elevation has its own masonry/vent/door treatment.
    g.box((0, -14.08, 5.46), (61.9, 0.16, 10.28), "brick" if pizza else "stone")
    _soft_box(g, (23, -14.19, 3.7), (3.6, 0.13, 6.75), "metal", 0.05)
    g.box((24.2, -14.29, 3.4), (0.12, 0.06, 0.75), "silver")
    for x in (-22, -8, 8):
        g.box((x, -14.2, 3.5), (3, 0.11, 1.6), "dark")
        for z in (3, 3.3, 3.6, 3.9):
            g.box((x, -14.28, z), (2.65, 0.04, 0.09), "metal")
    g.box((0, 0, 10.7), (62, 28, 0.3), "cream")
    for y in (-14.05, 14.05):
        g.box((0, y, 10.88), (62.4, 0.25, 0.66), "cream")
    for x in (-31.05, 31.05):
        g.box((x, 0, 10.88), (0.25, 28.3, 0.66), "cream")
    for x in (-18, 0, 18):
        for y in (-7, 7):
            _soft_box(g, (x, y, 10.48), (4.6, 1.1, 0.14), "metal", 0.035)
            g.box((x, y, 10.38), (4.35, 0.9, 0.05), "lamp")
    door = 20 if pizza else 0
    spans = ((-31, 17.2), (22.8, 31)) if pizza else ((-31, -2.8), (2.8, 31))
    for lo, hi in spans:
        count = round((hi - lo) / 8) if pizza else 3
        for i in range(count):
            a, b = lo + i * (hi - lo) / count, lo + (i + 1) * (hi - lo) / count
            (_arch_front if pizza else _rect_front)(g, a, b)
    _entry(g, door, pizza)
    _upper(g, Geometry, pizza)
    _service_roof(g, pizza)
    (_pizza_interior if pizza else _market_interior)(g)
    return g.build("PizzaShopHouse" if pizza else "MarketShopHouse")


def build(Geometry, window, balcony, materials):
    """Same call contract as quality_commercial.build; no canonical file writes."""
    for name, base in (("floorTile", "cream"), ("retailAccent", "white")):
        if name not in materials:
            material = materials[base].copy()
            material.name = name
            if name == "floorTile":
                material["roblox_material"] = "Concrete"
            else:
                material["tint_group"] = "RetailAccent"
            materials[name] = material
    objects = [
        house(Geometry, True),
        house(Geometry, False),
        shelf(Geometry),
        fridge(Geometry),
        checkout(Geometry),
        cart(Geometry),
    ]
    total = 0
    for obj in objects:
        obj.data.calc_loop_triangles()
        total += len(obj.data.loop_triangles)
        obj["Goal8OriginalCommercial"] = True
    if total > 56294:
        raise ValueError(f"Commercial replacement {total} exceeds the net +25k budget")
    return objects
