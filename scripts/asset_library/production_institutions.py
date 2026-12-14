"""Original civic/workplace architecture on the existing packed bbox/entry ABI.

No runtime mutations. Factory bays, source floor, six job approaches, showroom
platform, outside sign planes and all original object origins are preserved.
Blender +Y front, +Z up -> Roblox(x,z,-y), one unit = one stud.
"""

import math

from asset_library.production_housing import _append, _ring
from asset_library.production_transit import _extrude, _glass, _soft_box, _outline
from asset_library.production_commercial import _tube_path

NAMES = ("CarShowroom", "DrivingSchool", "BankBranch", "FactoryHall")
PACKED_BOUNDS = {
    "CarShowroom": ((-33, -19, 0), (33, 20.21, 20.9)),
    "DrivingSchool": ((-23.5, -15, 0), (23.5, 16.1, 20.9)),
    "BankBranch": ((-23, -16, 0), (23, 17.21, 20.9)),
    "FactoryHall": ((-48.7, -31.74, 0), (41.5, 31.5, 47)),
}


def _window(g, outer, hole, y, wall="plaster", frame="cream", mullion=True):
    _ring(g, outer, hole, y - 0.70, y - 0.10, wall, frame)
    a, b, c, d = hole
    _glass(
        g,
        [
            (a + 0.07, y - 0.30, c + 0.07),
            (b - 0.07, y - 0.30, c + 0.07),
            (b - 0.07, y - 0.30, d - 0.07),
            (a + 0.07, y - 0.30, d - 0.07),
        ],
    )
    # The ring's colored reveal already IS the frame; no hidden duplicate bars.
    if mullion:
        g.box(((a + b) / 2, y - 0.18, (c + d) / 2), (0.10, 0.11, d - c), frame)
    # One closed folded sill rather than several overlapping capped prisms.
    x0, x1 = a - 0.18, b + 0.18
    y0, y1 = y - 0.24, y + 0.27
    z = c - 0.12
    vertices = [
        (x0, y0, z),
        (x1, y0, z),
        (x1, y1, z - 0.04),
        (x0, y1, z - 0.04),
        (x0, y0, z + 0.14),
        (x1, y0, z + 0.14),
        (x1, y1, z + 0.04),
        (x0, y1, z + 0.04),
    ]
    g.mesh(
        vertices,
        [(0, 3, 2, 1), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)],
        frame,
    )


def _chair(g, x, y, z=2.7, material="navy", floor=1.2):
    _extrude(
        g, [(x + u, y + v) for u, v in _outline(2, 1.85, 0.16)], z - 0.10, z + 0.13, 2, material
    )
    _extrude(
        g,
        [
            (x - 0.98, z + 0.08),
            (x + 0.98, z + 0.08),
            (x + 0.98, z + 1.75),
            (x + 0.73, z + 1.95),
            (x - 0.73, z + 1.95),
            (x - 0.98, z + 1.75),
        ],
        y + 0.72,
        y + 0.94,
        1,
        material,
    )
    # The pedestal meets the actual visual floor instead of disappearing below it.
    g.box((x, y, (floor + z + 0.1) / 2), (0.28, 0.40, z - floor - 0.3), "dark")
    g.box((x, y, floor + 0.09), (1.65, 1.5, 0.18), "dark")


def _counter(g, x, y, width=10, material="wood"):
    _extrude(g, [(x + u, y + v) for u, v in _outline(width, 3.65, 0.16)], 1.2, 4.05, 2, material)
    g.box((x, y - 1.86, 2.5), (width - 0.5, 0.04, 2.1), "panelDark")
    _extrude(
        g, [(x + u, y + v) for u, v in _outline(width + 0.4, 3.95, 0.12)], 4.055, 4.305, 2, "stone"
    )
    _soft_box(g, (x + width * 0.18, y - 0.45, 4.82), (1.75, 0.16, 1.05), "dark", 0.04)
    g.box((x + width * 0.18, y - 0.54, 4.84), (1.47, 0.025, 0.78), "glassLight")
    g.box((x + width * 0.18, y - 0.30, 4.45), (0.35, 0.45, 0.16), "metal")
    g.box((x - width * 0.23, y + 0.5, 4.36), (1.4, 0.85, 0.08), "cream")


def _door(g, x, front):
    # The original leaf centre and jamb limits; this is still a closed display.
    _glass(
        g,
        [
            (x - 2.1, front + 0.35, 0.5),
            (x + 2.1, front + 0.35, 0.5),
            (x + 2.1, front + 0.35, 9.1),
            (x - 2.1, front + 0.35, 9.1),
        ],
    )
    for side in (-1, 1):
        g.box((x + side * 2.3, front + 0.45, 4.7), (0.22, 0.50, 9), "dark")
    g.box((x, front + 0.50, 9.3), (4.9, 0.50, 0.25), "dark")
    g.box((x, front + 1, 0.6), (5.4, 2, 0.4), "stone")
    g.tube((x + 1.5, front + 0.75, 4), (x + 1.5, front + 0.75, 5.3), 0.055, "silver", 8)


def _roof(g, w, d, material="metal", pitched=False):
    # Parapet and roof membrane have visible separate depth, including the rear.
    if pitched:
        a, b = w / 2 + 0.45, d / 2 + 0.4
        v = [(-a, -b, 18), (a, -b, 18), (0, -b, 20.9), (-a, b, 18), (a, b, 18), (0, b, 20.9)]
        first = len(g.faces)
        g.mesh(v, [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], "roof")
        g.materials[first : first + 2] = ["plaster", "plaster"]
    else:
        g.box((0, 0, 18.20), (w + 0.9, d + 0.8, 0.42), "roof")
    edge_z = 18.08 if pitched else 18.48
    for x in (-w / 2, w / 2):
        g.box((x, 0, 17.65), (0.30, d, 0.8), material)
        g.box((x, 0, edge_z), (0.52, d + 0.5, 0.13), "silver")
    for y in (-d / 2, d / 2):
        g.box((0, y, 17.65), (w, 0.30, 0.8), material)
        g.box((0, y, edge_z), (w + 0.5, 0.52, 0.13), "silver")
    for x in (-w * 0.28, w * 0.28):
        _extrude(g, [(x + u, -4 + v) for u, v in _outline(6, 4, 0.14)], 18.4, 20.9, 2, "metal")
        g.box((x, -1.97, 19.65), (5.5, 0.04, 1.85), "dark")
        for dz in (-0.6, 0, 0.6):
            g.box((x, -1.93, 19.65 + dz), (5.25, 0.03, 0.055), "silver")
    for side in (-1, 1):
        _tube_path(
            g,
            [
                (side * (w / 2 - 0.25), -d / 2 + 0.15, 17.7),
                (side * (w / 2 - 0.25), -d / 2 + 0.15, 1.5),
                (side * (w / 2 - 0.25), -d / 2 + 0.75, 0.8),
            ],
            0.09,
            "metal",
            6,
        )


def _canopy(g, x, front, max_y, material="metal", height=10, span=6.0):
    # The real canopy lip, not a hidden sentinel, maintains the packed extremum.
    start = front - 0.10
    g.box((x, (start + max_y) / 2, height), (span, max_y - start, 0.25), material)
    g.box((x, max_y - 0.055, height - 0.12), (span + 0.05, 0.11, 0.15), "silver")
    for side in (-1, 1):
        g.tube(
            (x + side * (span / 2 - 0.45), front - 0.05, height - 1.1),
            (x + side * (span / 2 - 0.45), max_y - 0.2, height - 0.15),
            0.055,
            "silver",
            6,
        )


def _side_windows(g, Geometry, w, d, wall, school=False):
    # Actual apertures in both side walls, with a straight enclosed rear facade.
    for side in (-1, 1):
        detail = Geometry()
        count = 2 if school else 3
        pitch = d / count
        for i in range(count):
            x = -d / 2 + (i + 0.5) * pitch
            _window(
                detail,
                (x - pitch / 2, x + pitch / 2, 1.2, 17.3),
                (x - pitch * 0.30, x + pitch * 0.30, 5.0 if school else 3.5, 11.6),
                w / 2,
                wall,
                "cream",
                school,
            )
        _append(g, detail, lambda x, y, z: (side * y, x, z))
    detail = Geometry()
    count = 4
    pitch = w / count
    for i in range(count):
        x = -w / 2 + (i + 0.5) * pitch
        _window(
            detail,
            (x - pitch / 2, x + pitch / 2, 1.2, 17.3),
            (x - pitch * 0.26, x + pitch * 0.26, 6.0, 11.2),
            d / 2,
            wall,
            "cream",
            school,
        )
    _append(g, detail, lambda x, y, z: (x, -y, z))


def _front(g, w, d, door_x, wall, header, school=False, bank=False):
    front = d / 2
    # Empty reserved runtime sign plane is in FRONT of this recessed fascia.
    g.box((0, front - 0.32, 14.50), (w - 1, 0.48, 5.6), header)
    g.box((0, front - 0.06, 11.72), (w - 0.5, 0.18, 0.18), "silver")
    edges = [-w / 2, -w * 0.24, 0, w * 0.24, door_x - 2.4, door_x + 2.4, w / 2]
    edges = sorted(set(round(x, 6) for x in edges))
    for a, b in zip(edges, edges[1:]):
        if b - a < 0.12 or a >= door_x - 2.41 and b <= door_x + 2.41:
            continue
        lower = 4.2 if school else 3.6 if bank else 2.6
        border = 0.85 if bank else 0.36
        hole = (a + border, b - border, lower, 10.9 if bank else 11.5)
        if hole[1] - hole[0] < 0.2:
            g.box(((a + b) / 2, front - 0.42, 6.5), (b - a, 0.65, 10.6), wall)
            continue
        _window(g, (a, b, 1.2, 11.7), hole, front, wall, "dark" if not school else "cream", school)
    for x in (-w / 2, w / 2):
        g.box((x, front - 0.3, 9.3), (0.36, 0.6, 16.2), wall)
    g.box((door_x, front - 0.35, 10.56), (4.8, 0.65, 2.4), wall)
    _door(g, door_x, front)


def _civic(Geometry, kind):
    showroom = kind == "CarShowroom"
    school = kind == "DrivingSchool"
    w, d = (64, 36) if showroom else (45, 28) if school else (44, 30)
    wall = "cream" if showroom else "brickLight" if school else "ivoryStone"
    header = "navy" if showroom else "plaster" if school else "stone"
    g = Geometry()
    g.box((0, 0, 0.6), (w + 2, d + 2, 1.2), "stone")
    if showroom:
        g.box((0, 0, 1.3), (w - 4, d - 4, 0.25), "silver")
    _side_windows(g, Geometry, w, d, wall, school)
    _front(g, w, d, w * 0.30, wall, header, school, not showroom and not school)
    _roof(g, w, d, "silver" if showroom else "stone", pitched=school)
    _canopy(
        g,
        w * 0.30,
        d / 2,
        20.21 if showroom else 16.1 if school else 17.21,
        "silver" if showroom else "warmMetal",
        height=11.2 if not showroom and not school else 10,
        span=8.7 if not showroom and not school else 6,
    )
    if not showroom and not school:
        for side in (-1, 1):
            g.box((w * 0.30 + side * 3.9, d / 2 + 0.25, 6.2), (0.75, 0.9, 10), "ivoryStone")
    if showroom:
        # Existing runtime car sits on this exact platform; no duplicated vehicle.
        _extrude(g, [(x - 10.24, y) for x, y in _outline(17, 22, 0.3)], 1.425, 1.775, 2, "dark")
        for x in (-18.3, -2.2):
            g.box((x, 0, 1.783), (0.06, 20.6, 0.012), "silver")
        _counter(g, w * 0.28, -5, 10)
        for x in (18, 24):
            _chair(g, x, -10, 3.0, "rubber", 1.425)
        for x in (-24, 0, 24):
            g.tube((x, d / 2 - 6, 12), (x, d / 2 - 6, 16), 0.065, "dark", 6)
            g.box((x, d / 2 - 6, 11.8), (3, 2, 0.20), "lamp")
        # A clean metal entrance portal and side fins distinguish the showroom.
        for x in (-31, -15.5, 0, 15.5, 31):
            g.box((x, d / 2 - 0.10, 8.8), (0.16, 0.22, 14.5), "silver")
    elif school:
        # Keep the board and six desk/chair rows; decorative heights fit the floor.
        g.box((0, -d / 2 + 1.2, 8), (25, 0.24, 7), "wood")
        g.box((0, -d / 2 + 1.4, 8), (24.4, 0.12, 6.4), "white")
        g.box((0, -d / 2 + 1.52, 4.75), (24.8, 0.42, 0.12), "metal")
        for x in (-12, 0, 12):
            for y in (-4, 5):
                _extrude(
                    g, [(x + u, y + v) for u, v in _outline(7, 3.4, 0.12)], 3.625, 3.875, 2, "wood"
                )
                for dx in (-2.8, 2.8):
                    g.box((x + dx, y, 2.4), (0.18, 2.8, 2.45), "dark")
                _chair(g, x, y + 3, 2.7, "teal")
        g.box((-18, -10, 3.0), (3.2, 4.0, 3.6), "wood")
        for z in (2, 3.2, 4.4):
            g.box((-18, -7.95, z), (2.8, 0.03, 0.11), "cream")
        for x in (-15, 0, 15):
            g.box((x, 0, 17.42), (1, 6, 0.06), "lamp")
    else:
        # Dormant bank is still authored: distinct counter/waiting area, no car pad.
        _counter(g, -5, -7, 18, "plaster")
        for x in (-10, 0):
            g.box((x, -6.5, 6.0), (0.12, 0.12, 3.4), "warmMetal")
            _glass(
                g, [(x - 4, -6.5, 4.6), (x + 4, -6.5, 4.6), (x + 4, -6.5, 7.4), (x - 4, -6.5, 7.4)]
            )
        for x in (-14, -6, 2):
            _chair(g, x, 4, 2.7, "navy")
        g.box((15, -10, 4.4), (3.4, 1.2, 6.4), "metal")
        g.box((15, -9.37, 5.2), (2.5, 0.04, 1.6), "glassLight")
        g.box((15, -9.35, 3.7), (1.5, 0.05, 0.12), "dark")
        for x in (-14, 0, 14):
            g.box((x, 0, 17.42), (1, 6, 0.06), "lamp")
    obj = g.build(kind)
    obj["ArtOnly"] = True
    return obj


def _factory_machine(g, x):
    # Existing outer-bay equipment footprint10x4; central work routes stay open.
    _soft_box(g, (x, 28, 1.4), (9.8, 3.8, 1.2), "metal", 0.10)
    for dx in (-3.6, 3.6):
        g.box((x + dx, 28, 4.9), (0.7, 3.0, 6.1), "metal")
    g.box((x, 28, 8.35), (9.8, 3.7, 1), "panelDark")
    g.box((x, 28, 5.5), (6.7, 2.6, 0.45), "silver")
    g.tube((x, 28, 5.8), (x, 28, 8.0), 0.46, "metal", 10)
    g.box((x + 3.6, 26.42, 4.6), (1.15, 0.18, 2.1), "dark")
    for z, m in ((4.1, "red"), (4.6, "olive"), (5.1, "yellow")):
        g.tube((x + 3.6, 26.31, z), (x + 3.6, 26.24, z), 0.10, m, 6)


def _factory(Geometry):
    g = Geometry()
    w, d = 80, 62
    g.box((0, 0, 0.4), (w, d, 0.8), "panel")
    # Real rear wall bays with high windows; no machinery across the six jobs.
    for x in (-30, -10, 10, 30):
        detail = Geometry()
        _window(
            detail,
            (x - 10, x + 10, 0.8, 24),
            (x - 5, x + 5, 10, 17),
            31,
            "brick",
            "brickLight",
            True,
        )
        _append(g, detail, lambda x, y, z: (x, -y, z))
    # A folded service return maintains the true packed rear extremum-31.74.
    g.box((0, -31.6, 2.1), (80, 0.28, 2.6), "brick")
    for side in (-1, 1):
        detail = Geometry()
        for y in (-23.25, -7.75, 7.75, 23.25):
            _window(
                detail,
                (y - 7.75, y + 7.75, 0.8, 24),
                (y - 3.8, y + 3.8, 12.5, 18.5),
                40,
                "brick",
                "brickLight",
                True,
            )
        _append(g, detail, lambda x, y, z: (side * y, x, z))
        # Downpipes and structural wall returns, deliberately inside bbox.
        g.tube((side * 39.1, -29, 1), (side * 39.1, -29, 23.5), 0.12, "metal", 8)
    for x in (-34, -17, 0, 17, 34):
        g.box((x, 31, 11), (1, 1, 22), "metal")
        g.box((x, 0, 23), (1, 62, 1), "metal")
        # Efficient three-piece knee braces, kept above entry/head volumes.
        for y in (-25, 25):
            g.tube((x, y, 22.5), (x, y * 0.70, 24.45), 0.13, "silver", 6)
    # Same stepped roofs and clear clerestory skyline, with separate sheet edges.
    g.box((0, -15, 25), (83, 32, 0.5), "roof")
    g.box((0, 16, 27), (83, 30, 0.5), "roof")
    for x in (-40, 40):
        g.box((x, -15, 24.65), (0.35, 32, 0.28), "silver")
        g.box((x, 16, 26.65), (0.35, 30, 0.28), "silver")
    for x in (-32, -16, 0, 16, 32):
        _glass(
            g,
            [
                (x - 7.7, 1.0, 25.35),
                (x + 7.7, 1.0, 25.35),
                (x + 7.7, 1.0, 26.65),
                (x - 7.7, 1.0, 26.65),
            ],
        )
        g.box((x - 8, 1.12, 26), (0.18, 0.18, 1.7), "silver")
    for y, z in ((-30.7, 25.28), (1, 25.30), (1.04, 26.70), (30.7, 27.28)):
        g.box((0, y, z), (82, 0.12, 0.12), "silver")
    for x in (-27, 27):
        g.box((x, 31, 20), (22, 0.6, 4), "panelDark")
        for dz in (-1.1, 0, 1.1):
            g.box((x, 31.34, 20 + dz), (20.8, 0.12, 0.11), "silver")
        _factory_machine(g, x)
    # Source chimney is part of the extension scaling ABI; keep genuine extrema.
    g.tube((-46, -20, 0), (-46, -20, 47), 2.4, "brick", 16)
    for z in (33, 38, 43):
        g.tube((-46, -20, z), (-46, -20, z + 0.5), 2.7, "cream", 16)
    # Low service cabinet away from all old workstation approaches.
    g.box((-34, -25, 3.9), (5, 2.3, 6.2), "metal")
    g.box((-34, -23.82, 4.0), (4.4, 0.08, 5.4), "panelDark")
    for z in (2, 3, 4, 5):
        g.box((-34, -23.75, z), (3.5, 0.05, 0.08), "silver")
    return g.build("FactoryHall")


def build(Geometry):
    objects = [_civic(Geometry, name) for name in NAMES[:3]] + [_factory(Geometry)]
    total = 0
    for obj in objects:
        obj.data.calc_loop_triangles()
        total += len(obj.data.loop_triangles)
        packed = tuple(
            tuple(round(f(v.co[k] for v in obj.data.vertices), 2) for k in range(3))
            for f in (min, max)
        )
        assert packed == PACKED_BOUNDS[obj.name], (obj.name, packed, PACKED_BOUNDS[obj.name])
    if total > 8400:
        raise ValueError(f"Institution raw triangle budget exceeded:{total}>8400")
    return objects
