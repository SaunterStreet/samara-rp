# -*- coding: utf-8 -*-
"""Original Samara landmark architecture, rebuilt on the existing game anchors.

Blender +Y is public front, +Z is up. Only the existing station lobby is
accessible; museum and theatre retain their closed runtime collision cores.
No photographs, logos, external meshes, publications or runtime mutations.
"""

import math

from mathutils import Vector

from asset_library.production_commercial import _extrude, _tube_path
from asset_library.production_housing import _append, _ring, _pane, _sill
from asset_library.production_malls import _floor, _soft_box, _display

NAMES = ("SamaraRailStation", "SoyuzMuseum", "KuibyshevOpera")
STATION_OUTLINE = ((-48, -29), (30, -42), (67, -5), (49, 39), (-29, 47))
# Lower front folds let the existing drum/dome read from the unchanged spawn.
STATION_TOPS = (88, 86, 92, 86, 94)
STATION_LOWER = (
    ((-48, -29), (30, -42)),
    ((30, -42), (67, -5)),
    ((67, -5), (49, 39)),
    ((49, 39), (25, 41.461538)),
    ((-31, 39), (-48, -29)),
)


def _beam(g, start, end, width, depth, normal=(0, 0, 1), material="silver"):
    a, b, n = Vector(start), Vector(end), Vector(normal).normalized()
    axis = (b - a).normalized()
    side = axis.cross(n).normalized()
    vertices = [
        tuple(p + side * u * width / 2 + n * v * depth / 2)
        for p in (a, b)
        for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))
    ]
    quads = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    g.mesh(vertices, [tri for a, b, c, d in quads for tri in ((a, b, c), (a, c, d))], material)


def _panel(g, a, b, lower_a, lower_b, upper_a, upper_b, material, thickness=0.08, offset=0):
    """Closed glass/spandrel prism on one actual vertical facade plane."""
    a, b = Vector(a), Vector(b)
    tangent = (b - a).normalized()
    n = Vector((tangent.y, -tangent.x))
    outline = [(a.x, a.y, lower_a), (b.x, b.y, lower_b), (b.x, b.y, upper_b), (a.x, a.y, upper_a)]
    vertices = [
        (x + n.x * (offset + d), y + n.y * (offset + d), z)
        for d in (-thickness / 2, thickness / 2)
        for x, y, z in outline
    ]
    # Explicit triangles make offline face topology reproducible for thin panels.
    quads = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    g.mesh(vertices, [tri for a, b, c, d in quads for tri in ((a, b, c), (a, c, d))], material)


def _curtain(g, a, b, bottom, top_a, top_b, columns, floors, material="stationBlue", spandrel=True):
    """A shared mullion grid, recessed closed panes and actual opaque floor bands."""
    a, b = Vector(a), Vector(b)
    delta = b - a
    n = Vector((delta.y, -delta.x)).normalized()
    for col in range(columns):
        u0, u1 = (col + 0.018) / columns, (col + 0.982) / columns
        aa, bb = a + delta * u0, a + delta * u1
        ta, tb = top_a + (top_b - top_a) * u0, top_a + (top_b - top_a) * u1
        for row in range(floors):
            f0, f1 = row / floors, (row + 1) / floors
            band = 0.13 if spandrel else 0.012
            low_a = bottom + (ta - bottom) * (f0 + band / floors)
            low_b = bottom + (tb - bottom) * (f0 + band / floors)
            high_a = bottom + (ta - bottom) * (f1 - 0.012 / floors)
            high_b = bottom + (tb - bottom) * (f1 - 0.012 / floors)
            _panel(
                g,
                aa,
                bb,
                low_a,
                low_b,
                high_a,
                high_b,
                "stationBlueLight" if (row + col * 3) % 13 == 0 else material,
                0.1,
                -0.13,
            )
    for row in range(floors):
        if not spandrel:
            break
        f = row / floors
        lo_a, lo_b = bottom + (top_a - bottom) * f, bottom + (top_b - bottom) * f
        _panel(
            g,
            a,
            b,
            lo_a,
            lo_b,
            lo_a + (top_a - bottom) * 0.13 / floors,
            lo_b + (top_b - bottom) * 0.13 / floors,
            "stationBlueDark",
            0.12,
        )
    for col in range(columns + 1):
        u = col / columns
        p = a + delta * u + n * 0.12
        _beam(
            g, (p.x, p.y, bottom), (p.x, p.y, top_a + (top_b - top_a) * u), 0.2, 0.27, (n.x, n.y, 0)
        )
    for row in range(floors + 1):
        f = row / floors
        _beam(
            g,
            (a.x + n.x * 0.12, a.y + n.y * 0.12, bottom + (top_a - bottom) * f),
            (b.x + n.x * 0.12, b.y + n.y * 0.12, bottom + (top_b - bottom) * f),
            0.18,
            0.24,
            (n.x, n.y, 0),
        )


def _lathe(g, center, profile, segments, material, closed_profile=False):
    cx, cy = center
    vertices = [
        (cx + r * math.cos(i * math.tau / segments), cy + r * math.sin(i * math.tau / segments), z)
        for z, r in profile
        for i in range(segments)
    ]
    faces = []
    for row in range(len(profile) if closed_profile else len(profile) - 1):
        nxt = (row + 1) % len(profile)
        for i in range(segments):
            j = (i + 1) % segments
            faces.append(
                (row * segments + i, row * segments + j, nxt * segments + j, nxt * segments + i)
            )
    if not closed_profile:
        faces += [
            tuple(reversed(range(segments))),
            tuple(range((len(profile) - 1) * segments, len(profile) * segments)),
        ]
    g.mesh(vertices, faces, material, True)


def _ring_tube(g, center, z, radius, tube_radius, material, steps=32, sides=5):
    _tube_path(
        g,
        [
            (
                center[0] + radius * math.cos(i * math.tau / steps),
                center[1] + radius * math.sin(i * math.tau / steps),
                z,
            )
            for i in range(steps)
        ],
        tube_radius,
        material,
        sides,
        True,
    )


def _station_tower(g):
    cx, cy, r, segments = 16, -10, 27, 32
    _lathe(g, (cx, cy), [(77, 26.55), (149, 26.55)], segments, "stationCore")
    for i in range(segments):
        a, b = i * math.tau / segments, (i + 1) * math.tau / segments
        aa = (cx + r * math.cos(a), cy + r * math.sin(a))
        bb = (cx + r * math.cos(b), cy + r * math.sin(b))
        for row in range(9):
            lo, hi = 79 + row * 71 / 9, 79 + (row + 1) * 71 / 9
            u0, u1 = 0.018, 0.982
            start = tuple(aa[k] + (bb[k] - aa[k]) * u0 for k in range(2))
            end = tuple(aa[k] + (bb[k] - aa[k]) * u1 for k in range(2))
            _panel(
                g,
                start,
                end,
                lo + 0.68,
                lo + 0.68,
                hi - 0.08,
                hi - 0.08,
                "stationBlueLight" if (i + row) % 17 == 0 else "stationBlue",
                0.09,
            )
        _beam(g, (aa[0], aa[1], 79), (aa[0], aa[1], 150), 0.17, 0.22, (math.cos(a), math.sin(a), 0))
    for row in range(9):
        z = 79 + row * 71 / 9
        # Share hidden caps between the spandrel and its folded metal edge.
        first = len(g.faces)
        _lathe(
            g,
            (cx, cy),
            [(z - 0.04, 27.05), (z + 0.56, 27.05), (z + 0.7, 27.14)],
            segments,
            "silver",
        )
        g.materials[first : first + segments] = ["stationBlueDark"] * segments
    _lathe(g, (cx, cy), [(148.8, 27.75), (151, 27.75)], 32, "dark")
    profile = [
        (152 + 16 * math.sin(i * math.pi / 16), max(0.02, 27 * math.cos(i * math.pi / 16)))
        for i in range(9)
    ]
    _lathe(g, (cx, cy), profile, 40, "stationBlue")
    for i in range(16):
        a = i * math.tau / 16
        _tube_path(
            g,
            [(cx + r * math.cos(a), cy + r * math.sin(a), z + 0.05) for z, r in profile],
            0.08,
            "silver",
            5,
        )
    for row in (1, 3, 5, 7):
        z, radius = profile[row]
        _lathe(g, (cx, cy), [(z - 0.025, radius + 0.07), (z + 0.125, radius + 0.07)], 40, "silver")
    for i in range(4):
        a = i * math.tau / 4
        g.tube((cx + 3 * math.cos(a), cy + 3 * math.sin(a), 168), (cx, cy, 182), 0.12, "silver", 5)
        for level in range(4):
            z, radius, rr = 168 + level * 3.5, 3 * (1 - level / 4), 3 * (1 - (level + 1) / 4)
            b = (i + 1) * math.tau / 4
            g.tube(
                (cx + radius * math.cos(a), cy + radius * math.sin(a), z),
                (cx + rr * math.cos(b), cy + rr * math.sin(b), z + 3.5),
                0.055,
                "silver",
                4,
            )
    g.tube((cx, cy, 180), (cx, cy, 188), 0.085, "silver", 8, 0.035)
    g.tube((cx, cy, 187.7), (cx, cy, 188.2), 0.22, "warmMetal", 8)


def _station_wings(g):
    for side in (-1, 1):
        cx = side * 78
        g.box((cx, -8, 15), (46.9, 40.8, 28), "stationCore")
        for a, b in (
            ((cx + 24, 13), (cx - 24, 13)),
            ((cx + 24, -29), (cx + 24, 13)),
            ((cx - 24, 13), (cx - 24, -29)),
            ((cx - 24, -29), (cx + 24, -29)),
        ):
            _curtain(g, a, b, 3, 29, 29, 6, 4)
        corners = [(cx - 26, -31, 29), (cx + 26, -31, 29), (cx + 26, 16, 29), (cx - 26, 16, 29)]
        peak = (cx, 0, 39)
        g.mesh(
            corners + [peak],
            [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)],
            "stationBlueLight",
        )
        for i, a in enumerate(corners):
            b = corners[(i + 1) % 4]
            _beam(g, a, b, 0.26, 0.26)
            _beam(g, a, peak, 0.22, 0.22, (0, 1, 0))
            for t in (0.33, 0.66):
                start = tuple(a[k] + (b[k] - a[k]) * t for k in range(3))
                _beam(g, start, peak, 0.1, 0.12, (0, 1, 0))
        # Roof/service returns give a credible rear instead of a bare core box.
        g.box((cx, -28.92, 1.5), (48, 0.4, 2.6), "ivoryStone")
        for x in (cx - 12, cx + 12):
            g.box((x, -29.22, 5.9), (3.2, 0.2, 7.2), "dark")
            g.box((x + 1.0, -29.36, 5.5), (0.1, 0.09, 0.65), "silver")


def _station_canopy(g):
    count = 16
    xs = [-35 + i * 66 / count for i in range(count + 1)]
    zs = [14 + 16 * (1 - (x / 35) ** 2) for x in xs]
    for y in (47, 62, 77):
        for i in range(count):
            a, b = (xs[i], y, zs[i]), (xs[i + 1], y, zs[i + 1])
            _beam(g, a, b, 0.25, 0.3, (0, 1, 0))
            _beam(g, (a[0], y, a[2] - 1.1), (b[0], y, b[2] - 1.1), 0.16, 0.22, (0, 1, 0))
            _beam(g, a, (b[0], y, b[2] - 1.1), 0.1, 0.14, (0, 1, 0))
            if y < 77:
                # Thin closed planar glass roof sections; no arbitrary open normals.
                z0, z1 = zs[i] + 0.16, zs[i + 1] + 0.16
                vertices = [
                    (x, yy, z + dz)
                    for dz in (-0.04, 0.04)
                    for x, yy, z in (
                        (xs[i], y, z0),
                        (xs[i + 1], y, z1),
                        (xs[i + 1], y + 15, z1),
                        (xs[i], y + 15, z0),
                    )
                ]
                g.mesh(
                    vertices,
                    [
                        (0, 3, 2, 1),
                        (4, 5, 6, 7),
                        (0, 1, 5, 4),
                        (1, 2, 6, 5),
                        (2, 3, 7, 6),
                        (3, 0, 4, 7),
                    ],
                    "stationBlueLight",
                )
                _beam(g, a, (a[0], y + 15, a[2]), 0.15, 0.2)
        for i in (0, count):
            x, top = xs[i], zs[i]
            g.tube((x, y, 0.22), (x, y, top), 0.32, "silver", 8)
            g.box((x, y, 0.37), (1, 1, 0.3), "stone")


def _station_clock(g):
    for z in (32, 44, 56):
        arc = [
            (44 + 5 * math.cos(i * math.pi / 16), 40 + 5 * math.sin(i * math.pi / 16))
            for i in range(17)
        ]
        _extrude(g, arc, z, z + 0.42, "silver", 2)
        _tube_path(g, [(x, y, z + 2.8) for x, y in arc], 0.08, "silver", 5)
        for i in range(0, 17, 2):
            x, y = arc[i]
            g.tube((x, y, z + 0.42), (x, y, z + 2.8), 0.06, "silver", 5)
    g.tube((44, 44, 67), (44, 44.38, 67), 4.4, "ivoryStone", 32)
    g.tube((44, 44.39, 67), (44, 44.55, 67), 3.95, "clockFace", 32)
    for i in range(12):
        a = i * math.tau / 12
        inner = 3.0 if i % 3 == 0 else 3.25
        g.tube(
            (44 + inner * math.sin(a), 44.64, 67 + inner * math.cos(a)),
            (44 + 3.65 * math.sin(a), 44.64, 67 + 3.65 * math.cos(a)),
            0.085,
            "dark",
            4,
        )
    g.tube((44, 44.72, 67), (44, 44.72, 69.75), 0.11, "dark", 5)
    g.tube((44, 44.73, 67), (46.1, 44.73, 66), 0.13, "dark", 5)
    g.tube((44, 44.72, 67), (44, 44.84, 67), 0.2, "warmMetal", 12)


def _lobby_bench(g, x, y):
    # One manufactured support under three molded seats, inside the old 8x2.6 proxy.
    for dx in (-3.0, 3.0):
        _tube_path(
            g,
            [
                (x + dx, y - 0.8, 0.36),
                (x + dx, y + 0.8, 0.36),
                (x + dx, y + 0.8, 1.43),
                (x + dx, y - 0.8, 1.43),
            ],
            0.08,
            "silver",
            6,
        )
    g.box((x, y, 1.28), (7.4, 0.28, 0.18), "metal")
    for dx in (-2.6, 0, 2.6):
        profile = [
            (y + 1.14, 1.53),
            (y + 1.14, 1.72),
            (y - 0.63, 1.86),
            (y - 0.95, 3.35),
            (y - 1.16, 3.35),
            (y - 0.9, 1.65),
        ]
        _extrude(g, profile, x + dx - 1.15, x + dx + 1.15, "teal", 0)
        for side in (-1, 1):
            _tube_path(
                g,
                [
                    (x + dx + side * 1.08, y - 0.6, 1.82),
                    (x + dx + side * 1.08, y - 0.5, 2.25),
                    (x + dx + side * 1.08, y + 0.65, 2.25),
                ],
                0.045,
                "silver",
                5,
            )


def _station_lobby(g, Geometry):
    f = Geometry()
    _floor(f, 56, 32)
    f.box((0, -15.7, 6), (56, 0.6, 11.6), "ivoryStone")
    f.box((0, 0, 11.9), (56, 32, 0.4), "cream")
    for side in (-1, 1):
        f.box((side * 27.7, 0, 6.4), (0.13, 32, 9.8), "glassLight")
        f.box((side * 27.3, 0, 1), (0.15, 32, 1.4), "stone")
        for y in (-16, -8, 0, 8, 16):
            f.box((side * 27.8, y, 6.1), (0.3, 0.24, 11.3), "silver")
    for a, b in ((-28, -4), (4, 28)):
        f.box(((a + b) / 2, 15.87, 5.6), (b - a, 0.1, 10.3), "glassLight")
        for x in range(a, b + 1, 4):
            edge = x + 0.08 if x == a else x - 0.08 if x == b else x
            f.box((edge, 16.1, 5.7), (0.16, 0.35, 10.5), "silver")
    for side in (-1, 1):
        x = side * 4.13
        f.box((x, 14.5, 5.5), (0.1, 3, 10.3), "glassLight")
        f.tube((x, 15, 3.8), (x, 15, 5.4), 0.06, "silver", 8)
    f.box((0, 16.3, 11.1), (57, 0.9, 1), "warmMetal")
    f.box((0, 16.6, 10.9), (55, 0.2, 0.2), "lamp")
    for x in (-16, 16):
        _soft_box(f, (x, -10, 1.83), (13, 3.5, 3), "wood", 0.13)
        f.box((x, -8.2, 0.85), (12.6, 0.08, 0.7), "dark")
        _soft_box(f, (x, -10, 3.5), (13.4, 3.8, 0.25), "stone", 0.08)
        for dx in (-4.2, 0, 4.2):
            f.box((x + dx, -8.18, 2.3), (0.045, 0.06, 1.9), "metal")
        _display(f, x, -10.7, 3.65, 1.6)
        f.box((x - 3.7, -9.4, 3.71), (1.5, 0.9, 0.08), "cream")
    for x in (-19, 19):
        for y in (-1, 8):
            _lobby_bench(f, x, y)
    # A real surround sits behind the existing runtime text panel at global y25.05.
    f.box((0, -15.32, 8.5), (29, 0.22, 3.1), "dark")
    for x in (-14.65, 14.65):
        f.box((x, -15.18, 8.5), (0.18, 0.25, 3.45), "silver")
    for x in (-24, 24):
        _soft_box(f, (x, -11, 2.85), (2, 1.5, 5), "metal", 0.09)
        f.box((x, -10.21, 3.8), (1.6, 0.08, 1.5), "glassLight")
        f.box((x, -10.15, 2.3), (0.9, 0.1, 0.14), "dark")
        f.box((x, -10.15, 1.8), (0.7, 0.1, 0.3), "rubber")
    for x in (-18, 0, 18):
        for y in (-8, 8):
            f.box((x, y, 11.5), (7, 1.3, 0.15), "dark")
            f.box((x, y, 11.4), (6.7, 1, 0.06), "lamp")
    f.box((0, 0, 0.329), (0.65, 31, 0.015), "yellow")
    for y in range(-14, 16, 2):
        f.box((0, y, 0.34), (0.55, 0.09, 0.01), "cream")
    _append(g, f, lambda x, y, z: (x - 3, y + 40, z))


def station(Geometry):
    g = Geometry()
    for i, a in enumerate(STATION_OUTLINE):
        j = (i + 1) % len(STATION_OUTLINE)
        _curtain(g, a, STATION_OUTLINE[j], 13, STATION_TOPS[i], STATION_TOPS[j], 7, 10)
    # An intentional faceted roof, never a warped five-sided n-gon.
    top = [(x, y, STATION_TOPS[i] + 0.2) for i, (x, y) in enumerate(STATION_OUTLINE)]
    vertices = top + [(8, 0, 107)] + [(x, y, z - 0.32) for x, y, z in top] + [(8, 0, 106.68)]
    faces = []
    for i in range(5):
        j = (i + 1) % 5
        faces += [(i, j, 5), (i + 6, 11, j + 6), (i, i + 6, j + 6, j)]
    g.mesh(vertices, faces, "silver")
    g.box((4, 0, 46), (68, 44, 68), "stationCore")
    g.box((4, 0, 6.1), (68, 44, 11.8), "stationCore")
    g.box((0, 0, 0.11), (150, 100, 0.22), "stone")
    for a, b in STATION_LOWER:
        length = math.dist(a, b)
        g.box(
            ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 1.5),
            (length, 0.8, 2.6),
            "ivoryStone",
            math.atan2(b[1] - a[1], b[0] - a[0]),
        )
        _curtain(g, a, b, 2.8, 13, 13, max(2, math.ceil(length / 9)), 1, spandrel=False)
    _station_wings(g)
    _station_tower(g)
    _station_canopy(g)
    _station_clock(g)
    _station_lobby(g, Geometry)
    _extrude(g, [(-24, 80), (-24, 113), (9, 83)], -18, -17.3, "silver", 0)
    return g.build("SamaraRailStation")


def _nozzle(g, x, y, bottom, radius, height):
    # Annular section forms an actual dark cavity with a folded metal lip.
    _lathe(
        g,
        (x, y),
        [
            (bottom, radius),
            (bottom + 0.12, radius * 1.02),
            (bottom + height, radius * 0.55),
            (bottom + height, radius * 0.43),
            (bottom, radius * 0.85),
        ],
        12,
        "metal",
        True,
    )
    _lathe(
        g,
        (x, y),
        [(bottom + height * 0.4, radius * 0.63), (bottom + height * 0.65, radius * 0.47)],
        8,
        "dark",
    )


def soyuz(Geometry):
    g = Geometry()
    # The same closed museum core, now with real front/window returns and service ends.
    g.box((0, -14.9, 6), (58.5, 36.5, 12), "ivoryStone")
    # Stop the eave behind the wing's y7 end wall; coincident silver/white
    # faces there caused a black rectangle on the otherwise finished wall.
    g.box((0, -14.1, 12.6), (64, 41.8, 1.2), "silver")
    for col in range(7):
        a, b = -30 + col * 60 / 7, -30 + (col + 1) * 60 / 7
        _ring(
            g,
            (a + 0.04, b - 0.04, 0.32, 11.95),
            (a + 0.55, b - 0.55, 1.4, 10.4),
            5.3,
            6.1,
            "ivoryStone",
            "silver",
        )
        _pane(g, (a + b) / 2, 5.42, 1.4, b - a - 1.22, 8.9)
    for side in (-1, 1):
        g.box((side * 29.7, -14, 1), (0.6, 39, 1.8), "stone")
        for y in (-27, -15, -3):
            g.box((side * 29.73, y, 6.5), (0.6, 0.3, 10.6), "cream")
    for x in (-21, 0, 21):
        g.box((x, -33.29, 6), (5.2, 0.18, 8.4), "metal")
        for z in (3.2, 3.7, 4.2, 4.7):
            g.box((x, -33.44, z), (4.6, 0.09, 0.12), "dark")
    # Independent closed side walls leave a real glazed slope above the closed
    # museum collision proxy, rather than laying glass over a solid wedge face.
    for lo, hi in ((-27, -26.6), (6.6, 7)):
        _extrude(g, [(-54, 0), (-30, 0), (-30, 23)], lo, hi, "ivoryStone")
    g.box((-30.2, -10, 11.5), (0.4, 34, 23), "ivoryStone")
    g.box((-42, -10, 0.11), (24, 34, 0.22), "stone")
    for i in range(6):
        y = -26.6 + i * 33.2 / 5
        _beam(g, (-53.9, y, 0.15), (-30.15, y, 22.95), 0.2, 0.3, (0, 1, 0))
    for i in range(5):
        x = -53.7 + 23.3 * i / 4
        z = (x + 54) * 23 / 24 + 0.05
        _beam(g, (x, -26.6, z), (x, 6.6, z), 0.13, 0.17)
    g.box((-53.85, -10, 0.2), (0.3, 33.2, 0.4), "metal")
    # Panes share the exact slope and stop short of the perimeter framing.
    for row in range(4):
        t0, t1 = row / 4, (row + 1) / 4
        x0, x1 = -53.7 + 23.3 * t0, -53.7 + 23.3 * t1
        z0, z1 = (x0 + 54) * 23 / 24 + 0.05, (x1 + 54) * 23 / 24 + 0.05
        for col in range(5):
            y0, y1 = -26.6 + col * 33.2 / 5 + 0.08, -26.6 + (col + 1) * 33.2 / 5 - 0.08
            verts = [
                (x + dx, y, z)
                for dx in (-0.035, 0.035)
                for x, y, z in ((x0, y0, z0), (x1, y0, z1), (x1, y1, z1), (x0, y1, z0))
            ]
            g.mesh(
                verts,
                [
                    (0, 3, 2, 1),
                    (4, 5, 6, 7),
                    (0, 1, 5, 4),
                    (1, 2, 6, 5),
                    (2, 3, 7, 6),
                    (3, 0, 4, 7),
                ],
                "stationBlue",
            )
    g.box((0, 18, 1), (44, 22, 2), "ivoryStone")
    _lathe(
        g,
        (0, 10),
        [
            (15, 4.2),
            (18, 4.2),
            (23, 3.1),
            (78, 3.1),
            (84, 2.4),
            (106, 2.4),
            (111, 2.9),
            (114, 3.4),
            (126, 3.4),
            (129, 2.7),
            (131, 1.2),
            (135, 0.04),
        ],
        28,
        "rocketWhite",
    )
    for lo, hi, r in ((15, 23, 4.23), (106, 110, 2.44), (125, 128.7, 3.44)):
        _lathe(g, (0, 10), [(lo, r), (hi, r)], 32, "rocketOrange")
    for z, r in ((27, 3.12), (45, 3.12), (63, 3.12), (80, 2.9), (94, 2.43), (119, 3.43)):
        _lathe(g, (0, 10), [(z, r), (z + 0.16, r)], 32, "silver")
    for a in (0, math.pi / 2, math.pi, math.pi * 1.5):
        cx, cy = math.cos(a) * 5.8, 10 + math.sin(a) * 5.8
        _lathe(
            g, (cx, cy), [(15, 3.1), (22, 3.1), (26, 3.5), (62, 2), (78, 0.04)], 28, "rocketWhite"
        )
        _lathe(g, (cx, cy), [(15.1, 3.14), (24, 3.54), (28, 3.45)], 28, "rocketOrange")
        for i in range(4):
            b = i * math.tau / 4
            _nozzle(g, cx + math.cos(b) * 1.3, cy + math.sin(b) * 1.3, 13.7, 0.76, 2.3)
        # Thin original fins, panel seams and equipment pads; no emblems or lettering.
        ux, uy, vx, vy = math.cos(a), math.sin(a), -math.sin(a), math.cos(a)
        points = [
            (cx + ux * u + vx * 0.12, cy + uy * u + vy * 0.12, z)
            for u, z in ((2, 24), (6, 16), (2, 16))
        ]
        back = [(x - vx * 0.24, y - vy * 0.24, z) for x, y, z in points]
        g.mesh(
            points + back,
            [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)],
            "silver",
        )
        for z in (31, 46, 60):
            r = 3.45 - (z - 26) / 36 * 1.45
            _lathe(g, (cx, cy), [(z, r + 0.025), (z + 0.14, r + 0.025)], 28, "silver")
        for z in (19, 23):
            g.box((cx + ux * 3.5, cy + uy * 3.5, z), (0.48, 0.48, 0.6), "rocketOrange")
    for x in (-5, 5):
        _beam(g, (x, -1, 12), (x, -1, 119), 0.75, 0.85, (0, 1, 0), "metal")
    for z in range(18, 118, 10):
        _beam(g, (-5, -1, z), (5, -1, z + 10), 0.23, 0.35, (0, 1, 0), "metal")
        _beam(g, (5, -1, z), (-5, -1, z + 10), 0.23, 0.35, (0, 1, 0), "metal")
    for side in (-1, 1):
        _beam(g, (side * 20, -12, 3), (side * 5, -1, 55), 0.65, 0.8, (0, 1, 0), "metal")
    return g.build("SoyuzMuseum")


def _opera_bay(g, x0, x1, y, z, width=3.25, height=5.6):
    x = (x0 + x1) / 2
    _ring(
        g,
        (x0 + 0.04, x1 - 0.04, z - 1, z + 8.5),
        (x - width / 2, x + width / 2, z, z + height),
        y - 1.0,
        y,
        "ivoryStone",
        "cream",
    )
    _pane(g, x, y - 0.72, z, width - 0.12, height - 0.1)
    _sill(g, x, y + 0.04, z - 0.15, width + 0.7)
    for dx in (-width / 2 - 0.2, width / 2 + 0.2):
        g.box((x + dx, y + 0.14, z + height / 2), (0.28, 0.3, height + 0.5), "cream")
    g.box((x, y + 0.24, z + height + 0.35), (width + 0.9, 0.55, 0.35), "cream")


def _opera_relief(g, cx):
    # An original abstract musical relief in a real recess, not a copied sculpture.
    _ring(
        g,
        (cx - 6.5, cx + 6.5, 7.5, 29),
        (cx - 5.3, cx + 5.3, 9, 27.7),
        34.85,
        35.35,
        "ivoryStone",
        "cream",
    )
    g.box((cx, 34.91, 18.35), (10.5, 0.08, 18.6), "stone")
    for k, z in enumerate((12.2, 17.2, 22.2)):
        _extrude(
            g,
            [
                (cx - 3.8, z),
                (cx - 0.8, z + 1.2),
                (cx + 3.8, z + 0.45),
                (cx + 3.8, z + 1.3),
                (cx - 0.7, z + 2),
                (cx - 3.8, z + 0.75),
            ],
            35,
            35.5,
            "ivoryStone",
        )
        g.tube(
            (cx + (-1 if k % 2 else 1) * 2.3, 35.2, z - 1.5),
            (cx + (-1 if k % 2 else 1) * 2.3, 35.52, z - 1.5),
            0.65,
            "cream",
            12,
        )


def theatre(Geometry):
    g = Geometry()
    # Recess the hidden cores behind the authored facades; physical proxy is unchanged.
    g.box((0, -4.5, 15), (188, 56.5, 30), "ivoryStone")
    g.box((0, -5.5, 23), (56, 58, 46), "ivoryStone")
    for side in (-1, 1):
        cx = side * 84
        g.box((cx, 5.55, 16), (22.5, 57, 32), "ivoryStone")
        for row in range(2):
            f = Geometry()
            for col in range(6):
                lo, hi = 30.75 + col * 6.5, 30.75 + (col + 1) * 6.5
                _opera_bay(f, lo, hi, 25.95, 7 + row * 10)
            _append(g, f, lambda x, y, z, s=side: (s * x, y, z))
        for col in range(7):
            x = side * (30.5 + col * 6.5)
            g.box((x, 26.15, 17.2), (0.55, 0.7, 21.3), "cream")
            g.box((x, 26.3, 27.7), (1.1, 0.9, 0.65), "ivoryStone")
        # Finish the courses between/above the window rings, with no dark open
        # slot where adjacent authored wall modules meet the hidden core.
        for z, height in ((5.65, 0.8), (15.75, 0.55), (28, 5)):
            g.box((side * 50.25, 25.72, z), (39.1, 0.46, height), "ivoryStone")
        _opera_relief(g, cx)
        for x in (cx - 7, cx + 7):
            g.box((x, 35.75, 18), (1.1, 0.9, 23), "cream")
            g.box((x, 35.9, 29), (1.8, 1.3, 0.8), "cream")
        # Deep side windows belong to the projecting end pavilion, not a flat overlay.
        f = Geometry()
        for y in (-17, -6, 5, 16, 27):
            _ring(
                f,
                (y - 4.8, y + 4.8, 7, 26.5),
                (y - 1.65, y + 1.65, 7.5, 24.5),
                95.35,
                96.1,
                "ivoryStone",
                "cream",
            )
            _pane(f, y, 95.6, 7.5, 3.18, 16.9)
            for dy in (-2.1, 2.1):
                f.box((y + dy, 96.22, 16), (0.45, 0.55, 18), "cream")
        _append(g, f, lambda x, y, z, s=side: (s * y, x, z))
        for z in (1, 5, 30.3, 32.5):
            g.box((cx, 6, z), (26, 60, 0.5), "cream")
    # Five original monumental glazing bays sit genuinely behind the portico.
    for x in (-20, -10, 0, 10, 20):
        _ring(
            g,
            (x - 4.8, x + 4.8, 2.5, 38),
            (x - 3.5, x + 3.5, 5, 35),
            24.8,
            25.95,
            "ivoryStone",
            "cream",
        )
        for row in range(3):
            _pane(g, x, 25.05, 5 + row * 10, 6.84, 9.85)
            g.box((x, 25.5, 5 + row * 10), (7.3, 0.3, 0.3), "silver")
        g.box((x - 1, 25.46, 20), (0.16, 0.25, 30), "cream")
    for z, w, d in ((1, 194, 62), (5, 192, 60), (30.5, 192, 61)):
        g.box((0, -4, z), (w, d, 0.55), "ivoryStone")
    for step in range(6):
        g.box((0, 34 + step * 0.65, step * 0.3 + 0.2), (66, 17 - step * 1.3, 0.35), "stone")
    for x in (-25, -15, -5, 5, 15, 25):
        _lathe(
            g,
            (x, 34),
            [
                (2.5, 1.75),
                (3.15, 1.75),
                (3.35, 1.45),
                (4, 1.35),
                (37.8, 1.16),
                (38.8, 1.24),
                (39.3, 1.65),
            ],
            24,
            "ivoryStone",
        )
        g.box((x, 34, 39.65), (3.7, 3.7, 0.7), "cream")
        for dx in (-1.2, 1.2):
            g.tube((x + dx, 34, 39.15), (x + dx, 34, 40), 0.35, "cream", 10)
    for z, w, d, h in (
        (41, 68, 17, 1),
        (43.5, 69, 18, 4),
        (46, 71, 19, 0.7),
        (47, 71, 19, 0.35),
        (49, 68, 17, 5),
    ):
        g.box((0, 33 if z < 49 else 32, z), (w, d, h), "ivoryStone")
    for x in range(-30, 31, 3):
        g.box((x, 42.18, 41.85), (0.7, 0.65, 0.55), "cream")
    for x in (-25, -8, 8, 25):
        g.box((x, 31, 52), (4.2, 3.2, 2), "cream")
        _lathe(g, (x, 31), [(53, 1.1), (53.8, 0.8), (54.6, 0.55), (55, 0.18)], 12, "ivoryStone")
    g.box((0, -4, 46.5), (61, 61, 1), "roof")
    g.box((0, -13, 50), (44, 28, 7), "ivoryStone")
    g.box((0, -13, 53.8), (46, 30, 0.6), "roof")
    for x in (-75, -50, -25, 0, 25, 50, 75):
        for z in (7, 19):
            f = Geometry()
            _opera_bay(f, x - 8, x + 8, 33.25, z, 5.8, 7.8)
            _append(g, f, lambda x, y, z: (x, -y, z))
        g.box((x + 7, -33.6, 16), (1, 0.75, 26), "ivoryStone")
    _ring(g, (-9, 9, 0.3, 14.6), (-7.5, 7.5, 0.4, 13), -33.55, -32.65, "ivoryStone", "cream")
    g.box((0, -33.7, 6.7), (15, 0.15, 12.6), "dark")
    for x in (-0.2, 0.2):
        g.box((x, -33.85, 6.5), (0.12, 0.12, 1.1), "silver")
    g.box((0, -36, 14), (20, 7, 0.5), "roof")
    return g.build("KuibyshevOpera")


def build(Geometry, window):
    """Replace quality_landmarks.build with the same names and call signature."""
    objects = [station(Geometry), soyuz(Geometry), theatre(Geometry)]
    total = 0
    for obj in objects:
        obj.data.calc_loop_triangles()
        total += len(obj.data.loop_triangles)
        obj["Goal8OriginalLandmark"] = True
    if total > 46000:
        raise ValueError(f"Landmarks {total} exceed the 46000-triangle slice budget")
    return objects
