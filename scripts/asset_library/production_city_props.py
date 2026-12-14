"""Original Goal8 street and courtyard objects, preserving existing runtime pivots.

Blender +Y front/+Z up. Closed authored geometry only; no downloaded models,
logos, gameplay interactions, invisible collision, or runtime physics changes.
"""

import math

from mathutils import Vector

NAMES = (
    "BusShelter",
    "GarageRow",
    "StreetLantern",
    "RoadSign",
    "Railing",
    "LindenTree",
    "Playground",
    "WasteShelter",
    "BushCluster",
    "TrafficMast",
    "VolgaFarBank",
    "CourtyardSet",
    "CycleRack",
    "Kiosk",
    "PosterStand",
    "GardenFence",
    "PlanterBarrier",
    "SportCourtKit",
    "CourtyardShed",
    "CitizenCap",
    "CitizenBag",
    "YardPingPong",
    "DryingFrame",
    "UtilityCabinet",
)


def _sweep(g, points, radius, material, sides=6):
    """One continuous manufactured tube, without caps at every bend."""
    points = list(map(Vector, points))
    vertices = []
    previous = None
    for i, point in enumerate(points):
        tangent = (points[min(i + 1, len(points) - 1)] - points[max(0, i - 1)]).normalized()
        u = tangent.cross(Vector((0, 0, 1)))
        if u.length < 0.01:
            u = tangent.cross(Vector((0, 1, 0)))
        u.normalize()
        if previous is not None and previous.dot(u) < 0:
            u = -u
        previous = u
        v = tangent.cross(u).normalized()
        ring_radius = radius[i] if isinstance(radius, (tuple, list)) else radius
        vertices.extend(
            tuple(
                point
                + ring_radius
                * (u * math.cos(a * math.tau / sides) + v * math.sin(a * math.tau / sides))
            )
            for a in range(sides)
        )
    faces = [tuple(reversed(range(sides)))]
    for row in range(len(points) - 1):
        for i in range(sides):
            j = (i + 1) % sides
            faces.append(
                (row * sides + i, row * sides + j, (row + 1) * sides + j, (row + 1) * sides + i)
            )
    faces.append(tuple(range((len(points) - 1) * sides, len(points) * sides)))
    g.mesh(vertices, faces, material, True)
    g.smooth[-1] = False
    g.smooth[-len(faces)] = False


def _extrude(g, outline, a, b, material, axis="Y"):
    def point(u, v, d):
        return (u, d, v) if axis == "Y" else (d, u, v) if axis == "X" else (u, v, d)

    n = len(outline)
    vertices = [point(u, v, d) for d in (a, b) for u, v in outline]
    faces = [tuple(reversed(range(n))), tuple(range(n, n * 2))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    g.mesh(vertices, faces, material)


def _rect(g, rows, material, corner=0.08):
    """Closed chamfered XY footprint loft: rows=(cx,cy,z,width,depth)."""
    vertices = []
    for x, y, z, width, depth in rows:
        a, b, c = width / 2, depth / 2, corner
        vertices.extend(
            (x + u, y + v, z)
            for u, v in (
                (-a + c, -b),
                (a - c, -b),
                (a, -b + c),
                (a, b - c),
                (a - c, b),
                (-a + c, b),
                (-a, b - c),
                (-a, -b + c),
            )
        )
    n = 8
    faces = [tuple(reversed(range(n)))]
    for row in range(len(rows) - 1):
        faces += [
            (row * n + i, row * n + (i + 1) % n, (row + 1) * n + (i + 1) % n, (row + 1) * n + i)
            for i in range(n)
        ]
    faces.append(tuple(range((len(rows) - 1) * n, len(rows) * n)))
    g.mesh(vertices, faces, material)


def _crown(g, centre, scale, material="leaf", phase=0, levels=5, sides=8):
    x, y, z = centre
    sx, sy, sz = scale
    vertices = [(x, y, z - sz)]
    for row in range(1, levels):
        phi = math.pi * row / levels
        for i in range(sides):
            angle = i * math.tau / sides
            ripple = 1 + 0.10 * math.sin(i * 2.1 + row * 0.9 + phase)
            vertices.append(
                (
                    x + math.sin(phi) * math.cos(angle) * sx * ripple,
                    y + math.sin(phi) * math.sin(angle) * sy * ripple,
                    z - math.cos(phi) * sz,
                )
            )
    vertices.append((x, y, z + sz))
    faces = [(0, 1 + (i + 1) % sides, 1 + i) for i in range(sides)]
    for row in range(levels - 2):
        a, b = 1 + row * sides, 1 + (row + 1) * sides
        faces += [(a + i, a + (i + 1) % sides, b + (i + 1) % sides, b + i) for i in range(sides)]
    last, top = 1 + (levels - 2) * sides, len(vertices) - 1
    faces += [(last + i, last + (i + 1) % sides, top) for i in range(sides)]
    g.mesh(vertices, faces, material, True)


def _bench(g):
    for side in (-1, 1):
        x = side * 3.55
        _sweep(
            g,
            [
                (x, -0.95, 0.08),
                (x, -0.82, 0.6),
                (x, -0.65, 1.48),
                (x, 0.82, 1.48),
                (x, 1.16, 2.2),
                (x, 1.28, 3.06),
            ],
            0.10,
            "dark",
            6,
        )
        _sweep(
            g,
            [(x, -0.72, 1.44), (x, -0.75, 2.12), (x, 0.7, 2.12), (x, 1.02, 1.55)],
            0.075,
            "dark",
            6,
        )
    for i in range(5):
        g.box((0, -0.85 + i * 0.42, 1.62), (8.4, 0.36, 0.16), "wood")
    for z in (2.2, 2.6, 3):
        g.box((0, 1.23, z), (8.4, 0.14, 0.32), "wood")
    g.box((0, 0.7, 1.32), (7.1, 0.12, 0.12), "metal")


def _bin(g, x, y):
    _rect(g, [(x, y, 0.10, 1.18, 1.18), (x, y, 2.45, 1.42, 1.42)], "dark", 0.16)
    for side in (-1, 1):
        for i in (-0.42, 0, 0.42):
            g.box((x + i, y + side * 0.70, 1.35), (0.28, 0.08, 1.95), "wood")
            g.box((x + side * 0.70, y + i, 1.35), (0.08, 0.28, 1.95), "wood")
    _rect(g, [(x, y, 2.44, 1.53, 1.53), (x, y, 2.62, 1.53, 1.53)], "metal", 0.16)
    g.box((x, y, 2.625), (0.95, 0.95, 0.03), "rubber")


def _shelter(Geometry):
    g = Geometry()
    for x in (-9, 9):
        for y in (-2.7, 2.7):
            g.box((x, y, 0.1), (0.6, 0.6, 0.2), "stone")
            g.tube((x, y, 0.2), (x, y, 10.25), 0.13, "metal", 8)
    for x in (-5.666667, 0, 5.666667):
        g.box((x, -2.7, 5.0), (5.5, 0.12, 8.0), "glassLight")
        g.box((x, -2.78, 5.2), (5.1, 0.035, 0.12), "white")
    for x in (-8.5, -2.833333, 2.833333, 8.5):
        g.box((x, -2.73, 5.1), (0.18, 0.18, 8.2), "metal")
    for side in (-1, 1):
        g.box((side * 9, 0, 5), (0.12, 5.5, 8), "glassLight")
        for y in (-2.7, 2.7):
            g.box((side * 9, y, 5.1), (0.22, 0.14, 8.3), "metal")
    outline = [(-4.05, 10.15)]
    outline += [(-4.05 + i * 8.1 / 8, 10.38 + 1.08 * math.sin(i * math.pi / 8)) for i in range(9)]
    outline += [(4.05, 10.15)]
    _extrude(g, outline, -10, 10, "roof", "X")
    for x in (-9, 9):
        points = [(x, -3.4 + i * 0.85, 10.26 + 1.0 * math.sin(i * math.pi / 8)) for i in range(9)]
        _sweep(g, points, 0.09, "silver", 6)
    for y in (-3.9, 3.9):
        g.box((0, y, 10.17), (19.8, 0.2, 0.2), "metal")
    # Seat dimensions and rear timetable remain at existing public-stop anchors.
    for i in range(4):
        g.box((0, -1 + i * 0.5, 2.2), (14, 0.42, 0.28), "wood")
    for x in (-5, 5):
        g.box((x, -0.2, 1.05), (0.32, 1.8, 2.1), "metal")
        g.box((x, -0.2, 0.1), (0.8, 2.0, 0.2), "stone")
    g.box((6, -2.46, 6), (3.2, 0.16, 3.7), "dark")
    g.box((6, -2.35, 6), (2.9, 0.04, 3.4), "cream")
    return g.build("BusShelter")


def _garages(Geometry):
    g = Geometry()
    for i in (-1, 0, 1):
        x = i * 17
        g.box((x, 0, 0.14), (16.5, 22, 0.28), "stone")
        g.box((x, -10.7, 5.4), (16.5, 0.6, 10.8), "brick")
        for side in (-1, 1):
            g.box((x + side * 7.95, 0, 5.4), (0.6, 22, 10.8), "brick")
        for dx in (-7.1, 7.1):
            g.box((x + dx, 10.8, 5.4), (1.7, 0.4, 10.8), "brickLight")
        g.box((x, 10.8, 10.1), (13, 0.4, 1.4), "brickLight")
        for side in (-1, 1):
            g.box((x + side * 6.6, 11.15, 4.8), (0.2, 0.28, 9.4), "dark")
        g.box((x, 11.15, 9.5), (13.4, 0.28, 0.2), "dark")
        for half in (-1, 1):
            g.box((x + half * 3.2, 10.99, 4.7), (6.3, 0.18, 9), "teal" if i == 0 else "metal")
            for z in (2, 7.3):
                g.box((x + half * 6.1, 11.15, z), (0.3, 0.18, 0.65), "dark")
        for z in (1.1, 2.5, 3.9, 5.3, 6.7, 8.1):
            g.box((x, 11.1, z), (12.5, 0.06, 0.045), "dark")
        for xx in (-0.35, 0.35):
            g.box((x + xx, 11.27, 4.5), (0.12, 0.12, 0.55), "silver")
        _extrude(
            g,
            [(-11.5, 11.03), (11.5, 11.26), (11.5, 11.65), (-11.5, 11.42)],
            x - 8.6,
            x + 8.6,
            "roof",
            "X",
        )
        g.box((x, -11.35, 11.12), (17.1, 0.23, 0.22), "metal")
        g.tube((x + 8, -11.3, 0.1), (x + 8, -11.3, 11.1), 0.08, "metal", 6)
    return g.build("GarageRow")


def _lantern(Geometry):
    g = Geometry()
    for z, r, h in ((0, 0.6, 0.18), (0.18, 0.42, 0.55), (0.73, 0.3, 0.2), (0.93, 0.22, 0.3)):
        g.tube((0, 0, z), (0, 0, z + h), r, "dark", 10, top_radius=r * 0.87)
    g.tube((0, 0, 1.15), (0, 0, 15), 0.20, "dark", 10, top_radius=0.11)
    for z in (1.25, 5.3, 13.0):
        g.tube((0, 0, z), (0, 0, z + 0.09), 0.26 if z < 2 else 0.19, "metal", 10)
    for side in (-1, 1):
        _sweep(
            g,
            [
                (0, 0, 13.6),
                (side * 0.7, 0, 14.4),
                (side * 1.8, 0, 14.85),
                (side * 2.9, 0, 14.6),
                (side * 3.8, 0, 14.05),
            ],
            0.105,
            "dark",
            6,
        )
        x = side * 3.8
        _rect(g, [(x, 0, 12.6, 1.22, 0.88), (x, 0, 13.8, 1.5, 1.1)], "lamp", 0.08)
        _rect(g, [(x, 0, 13.78, 2, 1.6), (x, 0, 14.12, 1.1, 0.8)], "dark", 0.08)
        g.box((x, 0, 12.56), (1.35, 0.98, 0.13), "dark")
        for dx in (-1, 1):
            for dy in (-1, 1):
                g.tube(
                    (x + dx * 0.61, dy * 0.44, 12.6),
                    (x + dx * 0.75, dy * 0.55, 13.8),
                    0.045,
                    "dark",
                    6,
                )
    return g.build("StreetLantern")


def _sign(Geometry):
    g = Geometry()
    g.tube((0, 0, 0), (0, 0, 9), 0.12, "metal", 8)
    g.box((0, 0.08, 7.2), (3.6, 0.23, 3.6), "white")
    g.box((0, 0.21, 7.2), (3.36, 0.03, 3.36), "navy")
    _extrude(g, [(-1.38, 5.86), (1.38, 5.86), (0, 8.55)], 0.23, 0.255, "white")
    g.tube((0, 0.27, 7.72), (0, 0.30, 7.72), 0.16, "dark", 8)
    for a, b, r in [
        ((0, 0.28, 7.45), (-0.12, 0.28, 6.95), 0.08),
        ((-0.12, 0.28, 7.15), (-0.55, 0.28, 6.8), 0.07),
        ((-0.12, 0.28, 7.15), (0.4, 0.28, 6.92), 0.07),
        ((-0.12, 0.28, 6.97), (-0.48, 0.28, 6.27), 0.08),
        ((-0.12, 0.28, 6.97), (0.48, 0.28, 6.38), 0.08),
    ]:
        g.tube(a, b, r, "dark", 5)
    for x in (-0.65, 0.65):
        g.box((x, -0.12, 7.2), (0.12, 0.2, 0.28), "dark")
    return g.build("RoadSign")


def _railing(Geometry, garden=False):
    g = Geometry()
    if garden:
        for x in (-6, 0, 6):
            g.box((x, 0, 1.8), (0.24, 0.28, 3.6), "dark")
            _rect(g, [(x, 0, 3.6, 0.32, 0.38), (x, 0, 3.71, 0.2, 0.26)], "metal", 0.035)
        for z in (0.75, 1.9, 3.05):
            g.box((0, 0, z), (12, 0.22, 0.22), "dark")
        for x in (-5, -4, -3, -2, -1, 1, 2, 3, 4, 5):
            g.box((x, 0, 1.9), (0.09, 0.12, 2.3), "dark")
        return g.build("GardenFence")
    for x in (-6, 6):
        g.tube((x, 0, 0), (x, 0, 4.5), 0.12, "dark", 8)
        g.tube((x, 0, 0.08), (x, 0, 0.3), 0.19, "metal", 8)
    for z in (1, 3.4):
        g.box((0, 0, z), (12, 0.15, 0.15), "dark")
    for x in (-5, -3.75, -2.5, -1.25, 0, 1.25, 2.5, 3.75, 5):
        g.box((x, 0, 2.2), (0.08, 0.12, 3.8), "dark")
    for x in (-3.75, 1.25):
        _sweep(g, [(x, 0, 1), (x + 0.625, 0, 1.7), (x + 1.25, 0, 1)], 0.045, "metal", 4)
    return g.build("Railing")


def _tree(Geometry, bush=False):
    g = Geometry()
    if bush:
        for i, (x, y) in enumerate(((-2, 0), (0, 0.6), (2, 0))):
            _crown(g, (x, y, 1.2), (1.8, 1.45, 1.2), "leaf" if i % 2 else "leafDark", i, 4)
        return g.build("BushCluster")
    _sweep(
        g,
        [(0, 0, 0), (0.08, 0.04, 3), (-0.08, 0.08, 6), (0.22, 0.04, 9.6)],
        (0.55, 0.54, 0.50, 0.17),
        "trunk",
        8,
    )
    crowns = [
        (-2.1, 0.7, 9.8, 3.0, 2.7, 3.7),
        (2.1, 0.4, 10.5, 3.0, 2.6, 3.5),
        (-1.2, -2.2, 11.5, 2.8, 2.6, 3.5),
        (1.4, 2.0, 11.6, 2.9, 2.7, 3.5),
        (-3.0, -0.4, 11.8, 2.3, 2.4, 2.8),
        (2.4, -1.8, 12.1, 2.6, 2.4, 2.7),
        (-1.5, 2.2, 12.2, 2.5, 2.2, 2.8),
        (-1.5, 0.2, 13.3, 2.7, 2.6, 3.3),
        (1.0, 0.2, 13.4, 2.7, 2.5, 3.3),
    ]
    for i, (x, y, z, a, b, c) in enumerate(crowns):
        g.tube((0, 0, 4.5 + i * 0.55), (x, y, z - 0.8), 0.15, "trunk", 6, top_radius=0.07)
        _crown(g, (x, y, z), (a, b, c), ["leaf", "leafDark", "leafLight"][i % 3], i, 6, 12)
    return g.build("LindenTree")


def _playground(Geometry):
    g = Geometry()
    g.box((-5, 0, 0.15), (8, 7, 0.3), "cream")
    for x in (-9, -1):
        g.box((x, 0, 0.5), (0.3, 7, 0.8), "wood")
    for y in (-3.5, 3.5):
        g.box((-5, y, 0.5), (8, 0.3, 0.8), "wood")
    for x in (3, 10):
        for y in (-3, 3):
            g.tube((x, y, 0), (x, 0, 7), 0.15, "teal", 8)
            g.box((x, y, 0.07), (0.45, 0.45, 0.14), "stone")
        g.tube((x, -1.4, 3.7), (x, 1.4, 3.7), 0.09, "metal", 6)
    g.tube((3, 0, 7), (10, 0, 7), 0.17, "teal", 8)
    for x in (5, 8):
        for y in (-0.65, 0.65):
            g.tube((x, y, 2.1), (x, y, 6.9), 0.025, "metal", 5)
        _rect(g, [(x, 0, 1.95, 1.9, 1.8), (x, 0, 2.15, 1.9, 1.8)], "rubber", 0.10)
    for x in (-1.7, 1.7):
        for y in (5.4, 8.5):
            g.tube((x, y, 0), (x, y, 5.6), 0.13, "terracotta", 6)
        _sweep(g, [(x, 5.4, 5.6), (x, 8.4, 5.6), (x, 9.2, 4.8)], 0.10, "teal", 6)
    g.box((0, 7, 4), (3.4, 3.1, 0.22), "wood")
    slide = [
        (8.45, 3.95),
        (9.2, 3.8),
        (13.6, 0.85),
        (15, 0.5),
        (15, 0.36),
        (13.5, 0.7),
        (9.1, 3.65),
        (8.45, 3.8),
    ]
    _extrude(g, slide, -1.7, 1.7, "silver", "X")
    for x in (-1.6, 1.6):
        _sweep(
            g, [(x, 8.45, 4.18), (x, 9.2, 4.03), (x, 13.6, 1.08), (x, 14.8, 0.73)], 0.07, "teal", 6
        )
    for z in (1, 2, 3):
        g.box((0, 5.3, z), (3.2, 0.7, 0.15), "wood")
    for x in (-1.5, 1.5):
        g.tube((x, 4.8, 0.2), (x, 5.8, 4.1), 0.08, "metal", 6)
    return g.build("Playground")


def _waste(Geometry):
    g = Geometry()
    for x in (-3, 0, 3):
        _rect(g, [(x, 0, 0.35, 1.85, 2.1), (x, 0, 2.55, 2.4, 2.8)], "olive", 0.13)
        _rect(g, [(x, 0, 2.55, 2.55, 2.95), (x, -0.08, 2.8, 2.48, 2.8)], "dark", 0.12)
        g.box((x, 1.46, 2.54), (1.1, 0.12, 0.16), "metal")
        for side in (-1, 1):
            g.tube((x + side * 0.9, 1.03, 0.31), (x + side * 1.12, 1.03, 0.31), 0.3, "rubber", 8)
        g.box((x, 1.43, 1.65), (0.7, 0.08, 0.4), "cream")
    for x in (-5.2, 5.2):
        for y in (-2.4, 2.4):
            g.box((x, y, 2.2), (0.2, 0.2, 4.4), "metal")
        for z in (0.7, 1.5, 2.3, 3.1):
            g.box((x, 0, z), (0.18, 4.8, 0.55), "wood")
    for z in (0.7, 1.5, 2.3, 3.1):
        g.box((0, -2.5, z), (10.5, 0.18, 0.55), "wood")
    _extrude(g, [(-3.1, 4.55), (2.5, 4.4), (2.5, 4.58), (-3.1, 4.725)], -5.5, 5.5, "roof", "X")
    return g.build("WasteShelter")


def _traffic(Geometry):
    g = Geometry()
    g.tube((0, 0, 0), (0, 0, 12.5), 0.16, "metal", 10)
    g.tube((0, 0, 0.0), (0, 0, 0.35), 0.3, "dark", 8)
    _rect(g, [(0, 0.05, 8.3, 1.7, 0.9), (0, 0.05, 12.7, 1.7, 0.9)], "dark", 0.12)
    for z in (9.2, 10.5, 11.8):
        # Actual lamps are runtime cylinders centred atY+.62, radius.45.
        # Closed rim aperture leaves their faces unobstructed; no baked red/green.
        n = 12
        v = []
        for y, r in ((0.50, 0.56), (0.61, 0.56), (0.61, 0.49), (0.50, 0.49)):
            v += [
                (math.cos(i * math.tau / n) * r, y, z + math.sin(i * math.tau / n) * r)
                for i in range(n)
            ]
        f = []
        for row in range(4):
            f += [
                (
                    row * n + i,
                    row * n + (i + 1) % n,
                    ((row + 1) % 4) * n + (i + 1) % n,
                    ((row + 1) % 4) * n + i,
                )
                for i in range(n)
            ]
        g.mesh(v, f, "dark", True)
        _extrude(
            g,
            [(-0.68, z + 0.51), (0.68, z + 0.51), (0.68, z + 0.64), (-0.68, z + 0.64)],
            0.55,
            1.32,
            "dark",
        )
    return g.build("TrafficMast")


def _far_bank(Geometry):
    g = Geometry()
    vertices = []
    n = 24
    for i in range(n + 1):
        x = -80 + 160 * i / n
        h = 3.6 + math.sin(i * 0.57) * 1.15 + math.sin(i * 1.67) * 0.5
        vertices += [(x, -13, -0.15), (x, -10, 0.25), (x, 0, h), (x, 22, h * 0.77), (x, 35, -0.3)]
    faces = []
    for i in range(n):
        faces += [
            (i * 5 + k, (i + 1) * 5 + k, (i + 1) * 5 + k + 1, i * 5 + k + 1) for k in range(4)
        ]
        faces.append((i * 5, (i + 1) * 5, (i + 1) * 5 + 4, i * 5 + 4))
    faces += [(4, 3, 2, 1, 0), tuple(range(n * 5, n * 5 + 5))]
    start = len(g.faces)
    g.mesh(vertices, faces, "leafDark", True)
    for i in range(n):
        g.materials[start + i * 5] = "stone"
    # Distant tree line is part of the authored ridge, not pasted building boxes.
    treeline = [
        (-72, 10, 6.5, 5, 1.3),
        (-61, 12, 7.2, 5.7, 1.6),
        (-50, 9, 7.5, 4.8, 1.2),
        (-39, 16, 8, 6, 1.8),
        (-27, 13, 7.8, 5.4, 1.4),
        (-18, 10, 7.5, 6.2, 1.7),
        (-4, 12, 8.5, 5.6, 1.5),
        (7, 15, 7.8, 5.2, 1.8),
        (17, 9, 7.4, 5.9, 1.3),
        (31, 12, 8.4, 6.1, 1.6),
        (44, 16, 7.8, 5.1, 1.4),
        (58, 12, 8, 5.7, 1.7),
        (71, 10, 6.8, 4.8, 1.3),
    ]
    for i, (x, y, sx, sy, sz) in enumerate(treeline):
        _crown(g, (x, y, 3.4), (sx, sy, sz), "leafDark" if i % 3 else "leaf", i, 4, 8)
    return g.build("VolgaFarBank")


def _courtyard(Geometry):
    g = Geometry()
    _bench(g)
    _bin(g, 5.7, 0)
    return g.build("CourtyardSet")


def _rack(Geometry):
    g = Geometry()
    for x in (-3, -1, 1, 3):
        points = [(x, -1, 0.12), (x, -1, 2.2)]
        points += [
            (x, -math.cos(i * math.pi / 8), 2.3 + math.sin(i * math.pi / 8) * 0.75)
            for i in range(9)
        ]
        points += [(x, 1, 0.12)]
        _sweep(g, points, 0.085, "silver", 6)
        for y in (-1, 1):
            g.box((x, y, 0.075), (0.5, 0.5, 0.15), "dark")
    return g.build("CycleRack")


def _kiosk(Geometry):
    g = Geometry()
    g.box((0, 0, 0.3), (14, 10, 0.6), "stone")
    # Service glazing and rear door are actual inset panels in a framed shell.
    g.box((0, 4.65, 1.9), (13.6, 0.3, 2.6), "plaster")
    for x in (-6.65, 6.65):
        g.box((x, 0, 1.9), (0.3, 9.6, 2.6), "plaster")
    # Rear leaf reaches the floor; split jambs/header form an actual recess.
    g.box((-5.725, -4.65, 4.7), (2.15, 0.3, 8.2), "wood")
    g.box((2.725, -4.65, 4.7), (8.15, 0.3, 8.2), "wood")
    g.box((-3, -4.65, 8.6), (3.3, 0.3, 0.4), "wood")
    for side in (-1, 1):
        x = side * 6.65
        g.box((x, 2.4, 6), (0.3, 4.5, 5.6), "wood")
        g.box((x, -4.1, 6), (0.3, 1.2, 5.6), "wood")
        g.box((x, -1.55, 3.6), (0.3, 4, 1.0), "wood")
        g.box((x, -1.55, 8.35), (0.3, 4, 0.9), "wood")
        g.box((side * 6.57, -1.55, 6), (0.08, 3.8, 3.7), "glassLight")
        g.box((side * 6.76, -1.55, 5.9), (0.05, 0.08, 3.7), "silver")
    for x in (-5.3, 5.3):
        g.box((x, 4.65, 6), (2.6, 0.3, 5.6), "wood")
    g.box((0, 4.5, 5.7), (7.8, 0.10, 4.0), "glass")
    for x in (-3.95, 0, 3.95):
        g.box((x, 4.61, 5.7), (0.1, 0.18, 4.2), "silver")
    g.box((0, 5, 3.75), (9.3, 0.9, 0.3), "stone")
    g.box((0, 4.87, 8.5), (14.3, 0.45, 1.2), "dark")
    g.box((-3, -4.7, 4.5), (3.25, 0.1, 7.8), "olive")
    for x in (-4.69, -1.31):
        g.box((x, -4.84, 4.5), (0.1, 0.12, 7.8), "dark")
    g.box((-3, -4.84, 8.45), (3.5, 0.12, 0.1), "dark")
    for z in (1.5, 7.3):
        g.box((-4.53, -4.81, z), (0.16, 0.12, 0.3), "metal")
    g.box((-1.65, -4.86, 4.5), (0.10, 0.13, 0.65), "silver")
    _extrude(
        g,
        [(-5.47, 9.6), (-4.5, 10.1), (6.02, 10.0), (6.02, 9.85), (-5.47, 9.45)],
        -7.6,
        7.6,
        "roof",
        "X",
    )
    for y in (-4.65, 4.65):
        g.box((0, y, 9.35), (13.6, 0.3, 1.1), "wood")
    for side in (-1, 1):
        g.box((side * 6.65, 0, 9.35), (0.3, 9.6, 1.1), "wood")
        _sweep(
            g,
            [(side * 7.5, -5.47, 9.525), (side * 7.5, -4.5, 10.025), (side * 7.5, 6.02, 9.925)],
            0.045,
            "metal",
            6,
        )
        g.tube((side * 6.75, -5.3, 0.2), (side * 6.75, -5.3, 9.55), 0.07, "metal", 6)
    g.box((0, -5.35, 9.56), (14.8, 0.16, 0.15), "metal")
    # Interior worktop actually supports the machine/cups; exterior ledge stays separate.
    g.box((0, 3.3, 3.78), (8, 2, 0.24), "stone")
    for x in (-3.5, 3.5):
        g.box((x, 3.3, 2.13), (0.2, 0.8, 3.06), "metal")
    # Original simple espresso machine, operator shelf and cup stack.
    _rect(g, [(-1, 3.2, 3.9, 2.8, 1.5), (-1, 3.2, 5.1, 2.8, 1.5)], "silver", 0.12)
    g.box((-1, 3.98, 4.5), (2.3, 0.05, 0.65), "dark")
    for x in (-1.7, -0.3):
        g.tube((x, 3.98, 4.3), (x, 4.2, 4.3), 0.09, "silver", 6)
    g.box((-0.9, 3.3, 5.15), (2.2, 1.1, 0.1), "metal")
    for i in range(3):
        g.tube((2, 3.3, 3.9 + i * 0.12), (2, 3.3, 4.4 + i * 0.12), 0.2, "cream", 8, top_radius=0.27)
    return g.build("Kiosk")


def _poster(Geometry):
    g = Geometry()
    for x in (-2.8, 2.8):
        g.tube((x, 0, 0), (x, 0, 8.5), 0.10, "dark", 8)
        g.box((x, 0, 0.08), (0.55, 0.55, 0.16), "metal")
    g.box((0, -0.04, 5.4), (6.4, 0.32, 6.8), "dark")
    g.box((0, 0.15, 5.4), (5.8, 0.08, 6.2), "cream")
    for x in (-3.25, 3.25):
        g.box((x, 0, 5.4), (0.13, 0.6, 7), "silver")
    for z in (1.95, 8.85):
        g.box((0, 0, z), (6.5, 0.6, 0.1), "silver")
    for x in (-3.14, 3.14):
        for z in (3.4, 7.4):
            g.box((x, 0.12, z), (0.12, 0.15, 0.35), "metal")
    return g.build("PosterStand")


def _planter(Geometry):
    g = Geometry()
    # Four shaped walls, not a solid block with leaves sitting on its cap.
    for y in (-0.93, 0.93):
        _rect(g, [(0, y, 0.1, 7.7, 0.22), (0, y, 1.97, 8, 0.28)], "ivoryStone", 0.04)
        g.box((0, y, 2.05), (8.2, 0.42, 0.18), "stone")
    for side in (-1, 1):
        _rect(
            g,
            [(side * 3.74, 0, 0.1, 0.22, 1.65), (side * 3.85, 0, 1.97, 0.3, 1.9)],
            "ivoryStone",
            0.04,
        )
    g.box((0, 0, 0.15), (7.7, 1.9, 0.3), "stone")
    g.box((0, 0, 1.85), (7.4, 1.5, 0.15), "trunk")
    for i, x in enumerate((-2.6, -1.3, 0, 1.3, 2.6)):
        _crown(
            g,
            (x, 0, 2.35),
            (0.7, 0.65, 0.7 if i == 3 else 0.55),
            "leaf" if i % 2 else "leafDark",
            i,
            3,
            6,
        )
    return g.build("PlanterBarrier")


def _sports(Geometry):
    g = Geometry()
    for x, h in ((-5, 7), (-1, 7), (3, 5.2), (6, 5.2)):
        g.tube((x, 0, 0), (x, 0, h), 0.13, "navy", 8)
        g.tube((x, 0, 0.04), (x, 0, 0.28), 0.24, "dark", 8)
    _sweep(g, [(-5, 0, 6.85), (-4.85, 0, 7), (-1.15, 0, 7), (-1, 0, 6.85)], 0.11, "silver", 6)
    for z in (1, 2, 3, 4, 5):
        g.tube((3, 0, z), (6, 0, z), 0.09, "silver", 6)
    for y in (-2, 2):
        for x in (-3, 3):
            g.tube((x, y, 0.0), (x, y, 3.2), 0.12, "navy", 8)
        _sweep(
            g, [(-3.4, y, 3.05), (-3.25, y, 3.2), (3.25, y, 3.2), (3.4, y, 3.05)], 0.12, "silver", 6
        )
    return g.build("SportCourtKit")


def _shed(Geometry):
    g = Geometry()
    g.box((0, 0, 0.1), (8, 6, 0.2), "stone")
    for x in (-3.85, 3.85):
        g.box((x, 0, 3.3), (0.3, 6, 6.6), "wood")
    g.box((0, -2.85, 3.3), (8, 0.3, 6.6), "wood")
    for x in (-2.9, 2.9):
        g.box((x, 2.85, 3.3), (2.2, 0.3, 6.6), "wood")
    g.box((0, 2.85, 6.1), (3.6, 0.3, 1), "wood")
    g.box((0, 3.02, 2.7), (3.4, 0.12, 5.4), "olive")
    for x in (-1.8, 1.8):
        g.box((x, 3.12, 2.8), (0.16, 0.18, 5.6), "dark")
    g.box((0, 3.12, 5.6), (3.75, 0.18, 0.16), "dark")
    for z in (1.1, 4.4):
        g.box((0, 3.2, z), (3.3, 0.1, 0.13), "metal")
    g.box((1.15, 3.28, 2.7), (0.12, 0.15, 0.4), "silver")
    for y in (-3.03, 3.03):
        for x in (-3, -2, -1, 0, 1, 2, 3):
            g.box((x, y, 3.3), (0.025, 0.05, 6.2), "dark")
    for x in (-4.0, 4.0):
        for y in (-2, -1, 0, 1, 2):
            g.box((x, y, 3.3), (0.03, 0.025, 6.2), "dark")
    _extrude(
        g,
        [(-3.275, 6.5), (0, 8), (3.275, 6.5), (3.275, 6.35), (0, 7.82), (-3.275, 6.35)],
        -4.3,
        4.3,
        "roof",
        "X",
    )
    _extrude(g, [(-3, 6.5), (0, 7.8), (3, 6.5)], -3.85, 3.85, "wood", "X")
    for x in (-4.15, 4.15):
        g.tube((x, -3.13, 0.1), (x, -3.13, 6.5), 0.07, "metal", 6)
    return g.build("CourtyardShed")


def _cap(Geometry):
    g = Geometry()
    n = 12
    vertices = []
    rows = [(0, 0.86), (0.12, 0.88), (0.36, 0.74), (0.52, 0.42)]
    for z, r in rows:
        vertices += [
            (math.cos(i * math.tau / n) * r, math.sin(i * math.tau / n) * r, z) for i in range(n)
        ]
    vertices += [(0, 0, 0.55)]
    faces = [tuple(reversed(range(n)))]
    for row in range(len(rows) - 1):
        faces += [
            (row * n + i, row * n + (i + 1) % n, (row + 1) * n + (i + 1) % n, (row + 1) * n + i)
            for i in range(n)
        ]
    faces += [
        ((len(rows) - 1) * n + i, (len(rows) - 1) * n + (i + 1) % n, len(vertices) - 1)
        for i in range(n)
    ]
    g.mesh(vertices, faces, "navy", True)
    brim = [
        (-0.75, 0.26),
        (-0.83, 0.62),
        (-0.62, 0.98),
        (-0.25, 1.075),
        (0.25, 1.075),
        (0.62, 0.98),
        (0.83, 0.62),
        (0.75, 0.26),
    ]
    _extrude(g, brim, 0.015, 0.085, "navy", "Z")
    for angle in (0, math.pi * 0.5, math.pi, math.pi * 1.5):
        _sweep(
            g,
            [(math.cos(angle) * r, math.sin(angle) * r, z + 0.006) for z, r in rows[1:]],
            0.007,
            "metal",
            4,
        )
    return g.build("CitizenCap")


def _bag(Geometry):
    g = Geometry()
    _rect(g, [(0, 0, -1.025, 0.64, 0.36), (0, 0, 0.1, 0.8, 0.45)], "cream", 0.055)
    for y in (-0.13, 0.13):
        _sweep(
            g,
            [
                (-0.22, y, 0.09),
                (-0.22, y, 0.36),
                (-0.15, y, 0.49),
                (0.15, y, 0.49),
                (0.22, y, 0.36),
                (0.22, y, 0.09),
            ],
            0.025,
            "wood",
            5,
        )
    g.box((0, 0.232, -0.44), (0.48, 0.02, 0.57), "olive")
    g.box((0, 0, 0.08), (0.72, 0.15, 0.035), "dark")
    return g.build("CitizenBag")


def _pingpong(Geometry):
    g = Geometry()
    g.box((0, 0, 3), (8, 4.5, 0.28), "teal")
    for x in (-2.7, 2.7):
        _rect(g, [(x, 0, 0, 0.8, 3.3), (x, 0, 2.8, 0.45, 3.3)], "stone", 0.06)
    for y in (-2.12, 0, 2.12):
        g.box((0, y, 3.16), (7.8, 0.07, 0.025), "white")
    for x in (-3.85, 3.85):
        g.box((x, 0, 3.16), (0.07, 4.3, 0.025), "white")
    for y in (-2.27, 2.27):
        g.tube((0, y, 3.14), (0, y, 3.87), 0.045, "metal", 6)
    for z in (3.25, 3.48, 3.7):
        g.box((0, 0, z), (0.035, 4.5, 0.025), "silver")
    for y in (-1.8, -1.2, -0.6, 0, 0.6, 1.2, 1.8):
        g.box((0, y, 3.48), (0.035, 0.025, 0.55), "silver")
    return g.build("YardPingPong")


def _drying(Geometry):
    g = Geometry()
    for x in (-4, 4):
        _sweep(g, [(x, 0, 0), (x, 0, 6.05), (x, 0, 6.2), (x, 1.9, 6.2)], 0.11, "olive", 6)
        g.tube((x, -2, 6.2), (x, 0, 6.2), 0.1, "olive", 6)
    for y in (-1.8, -0.6, 0.6, 1.8):
        g.tube((-4, y, 6.2), (4, y, 6.2), 0.022, "silver", 5)
    # Slightly folded cloth is closed/thick, so backface viewing remains valid.
    for x, y, w, h, colour in ((-1.3, -0.6, 2.1, 2.8, "cream"), (1.4, 1.8, 1.7, 2.2, "teal")):
        outline = [
            (x - w / 2, 6.18),
            (x - w / 4, 6.12),
            (x, 6.18),
            (x + w / 4, 6.12),
            (x + w / 2, 6.18),
            (x + w / 2, 6.18 - h),
            (x + w / 4, 6.12 - h),
            (x, 6.18 - h),
            (x - w / 4, 6.12 - h),
            (x - w / 2, 6.18 - h),
        ]
        _extrude(g, outline, y - 0.018, y + 0.018, colour)
        for dx in (-w * 0.35, w * 0.35):
            g.box((x + dx, y, 6.19), (0.09, 0.09, 0.15), "wood")
    return g.build("DryingFrame")


def _cabinet(Geometry):
    g = Geometry()
    g.box((0, 0, 0.3), (3.4, 2.2, 0.6), "stone")
    _rect(g, [(0, 0, 0.6, 3, 1.8), (0, 0, 4.5, 3, 1.8)], "metal", 0.06)
    g.box((0, 0.93, 2.5), (2.75, 0.08, 3.8), "dark")
    g.box((0, 0.99, 2.5), (2.55, 0.06, 3.62), "olive")
    for x in (-1.16, 1.16):
        g.box((x, 1.06, 2.4), (0.13, 0.1, 0.5), "silver")
    for z in (3.35, 3.6, 3.85):
        g.box((0, 1.07, z), (1.75, 0.04, 0.1), "dark")
        g.box((0, 1.1, z + 0.055), (1.85, 0.11, 0.035), "metal")
    for z in (1.2, 3.8):
        g.box((-1.28, 1.08, z), (0.12, 0.12, 0.28), "metal")
    _rect(g, [(0, 0, 4.5, 3.25, 2.1), (0, 0, 4.72, 3.1, 1.95)], "metal", 0.06)
    g.box((0, 1.04, 2.1), (0.52, 0.035, 0.42), "cream")
    return g.build("UtilityCabinet")


def build(Geometry):
    objects = [
        _shelter(Geometry),
        _garages(Geometry),
        _lantern(Geometry),
        _sign(Geometry),
        _railing(Geometry),
        _tree(Geometry),
        _playground(Geometry),
        _waste(Geometry),
        _tree(Geometry, True),
        _traffic(Geometry),
        _far_bank(Geometry),
        _courtyard(Geometry),
        _rack(Geometry),
        _kiosk(Geometry),
        _poster(Geometry),
        _railing(Geometry, True),
        _planter(Geometry),
        _sports(Geometry),
        _shed(Geometry),
        _cap(Geometry),
        _bag(Geometry),
        _pingpong(Geometry),
        _drying(Geometry),
        _cabinet(Geometry),
    ]
    assert tuple(obj.name for obj in objects) == NAMES
    total = 0
    for obj in objects:
        obj.data.calc_loop_triangles()
        total += len(obj.data.loop_triangles)
        obj["ArtOnly"] = True
    if total > 14000:
        raise ValueError(f"City props raw budget exceeded: {total}>14000")
    return objects
