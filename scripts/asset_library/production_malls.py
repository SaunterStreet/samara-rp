# -*- coding: utf-8 -*-
"""Original shopping architecture with the unchanged existing retail layout.

Blender +Y faces the street, +Z is up. Ground floors are genuinely hollow;
upper/service floors remain closed. Runtime owns signs, colliders and shared
retail fixtures. build writes layout only under its explicit root argument.
"""

import json
import math

from asset_library.production_commercial import _extrude, _tube_path
from asset_library.production_housing import _append, _ring, _pane, _sill

NAMES = ("VolgaMall", "NeighborhoodMall")


def _soft_box(g, pos, size, material, radius=0.1):
    """A manufactured chamfered prism; no hidden bevel rings on thin panels."""
    axis = min(range(3), key=lambda k: size[k])
    axes = (1, 2) if axis == 0 else (0, 2) if axis == 1 else (0, 1)
    a, b = (size[k] / 2 for k in axes)
    r = min(radius, a * 0.3, b * 0.3)
    outline = [
        (-a + r, -b),
        (a - r, -b),
        (a, -b + r),
        (a, b - r),
        (a - r, b),
        (-a + r, b),
        (-a, b - r),
        (-a, -b + r),
    ]
    outline = [(u + pos[axes[0]], v + pos[axes[1]]) for u, v in outline]
    _extrude(g, outline, pos[axis] - size[axis] / 2, pos[axis] + size[axis] / 2, material, axis)


def _table_set(g, x, y):
    _soft_box(g, (x, y, 2.6), (3.6, 3.4, 0.25), "wood", 0.18)
    g.tube((x, y, 0.45), (x, y, 2.47), 0.13, "metal", 8)
    _soft_box(g, (x, y, 0.38), (1.9, 1.8, 0.12), "dark", 0.07)
    g.box((x + 0.8, y, 2.98), (0.44, 0.5, 0.55), "cream")
    for sign in (-1, 1):
        cy = y + sign * 3.1
        for dx in (-0.57, 0.57):
            _tube_path(
                g,
                [
                    (x + dx, cy + sign * 0.63, 2.3),
                    (x + dx, cy + sign * 0.67, 0.39),
                    (x + dx, cy - sign * 0.65, 0.39),
                    (x + dx, cy - sign * 0.68, 1.64),
                ],
                0.065,
                "metal",
                6,
            )
        _soft_box(g, (x, cy, 1.75), (1.65, 1.55, 0.22), "wood", 0.14)
        _soft_box(g, (x, cy + sign * 0.66, 2.73), (1.6, 0.18, 1.55), "wood", 0.09)
        g.box((x, cy + sign * 0.55, 2.77), (1.22, 0.04, 0.83), "terracotta")


def _gable(g, left, right, bottom, peak, y0, y1):
    """Closed sloped roof strips and actual triangular glazed end apertures."""
    cx = (left + right) / 2
    _extrude(
        g,
        [
            (left, bottom),
            (cx, peak),
            (right, bottom),
            (right - 0.55, bottom),
            (cx, peak - 0.55),
            (left + 0.55, bottom),
        ],
        y0,
        y1,
        "roof",
    )
    outer = [(left, bottom), (right, bottom), (cx, peak)]
    inner = [(left + 1.0, bottom + 0.55), (right - 1.0, bottom + 0.55), (cx, peak - 0.8)]
    for front in (y0, y1):
        outward = -1 if front == y0 else 1
        for i in range(3):
            j = (i + 1) % 3
            _extrude(
                g, [outer[i], outer[j], inner[j], inner[i]], front - 0.09, front + 0.09, "silver"
            )
        pane = front - outward * 0.16
        _extrude(g, inner, pane - 0.035, pane + 0.035, "glass")
        for x in (cx - (right - left) * 0.3, cx, cx + (right - left) * 0.3):
            top = peak - 0.8 - abs(x - cx) / ((right - left) / 2 - 1) * (peak - bottom - 1.35)
            g.tube(
                (x, front + outward * 0.12, bottom + 0.55),
                (x, front + outward * 0.12, top),
                0.065,
                "silver",
                6,
            )


def _plans():
    plans = {
        "VolgaMall": dict(
            W=136,
            D=76,
            H=42,
            Doors=[[-44, 8], [9, 6], [48, 6]],
            Shops=[
                dict(Brand="Magnolia", X=-37, Width=54),
                dict(Brand="Burger", X=9, Width=28),
                dict(Brand="Electronics", X=48, Width=32),
            ],
            Fixtures=[],
            Colliders=[],
        ),
        "NeighborhoodMall": dict(
            W=96,
            D=48,
            H=23,
            Doors=[[-18, 6], [24, 6]],
            Shops=[dict(Brand="Market", X=-24, Width=40), dict(Brand="Bakery", X=24, Width=40)],
            Fixtures=[],
            Colliders=[],
        ),
    }

    def collider(p, name, position, size):
        p["Colliders"].append(dict(Name=name, Position=position, Size=size))

    def fixture(p, name, x, y):
        p["Fixtures"].append(dict(Asset=name, Position=[x, 0, -y]))
        size, height = {
            "RetailShelf": ([12, 5.4, 2.8], 2.7),
            "RetailFridge": ([24, 6.2, 2.5], 3.3),
            "RetailCheckout": ([6.8, 3.5, 3.1], 1.75),
            "RetailCart": ([1.7, 3.3, 2.5], 1.65),
        }[name]
        if name != "RetailCart":
            collider(p, name, [x, height, -y], size)

    p = plans["VolgaMall"]
    collider(p, "MarketBackWall", [-37, 5.8, 24.8], [52, 11.5, 0.6])
    for x in (-62.8, -11.2):
        collider(p, "MarketSideWall", [x, 5.8, -5], [0.6, 11.5, 60])
    for x in (-53, -37, -21):
        for y in (-10, 7):
            fixture(p, "RetailShelf", x, y)
    fixture(p, "RetailFridge", -37, -22)
    fixture(p, "RetailCheckout", -19, 29)
    for x in (-60, -58):
        fixture(p, "RetailCart", x, 40)
    collider(p, "BistroCounter", [9, 1.8, -16], [23.5, 3.6, 3.5])
    for y in (10, 24):
        collider(p, "ElectronicsTable", [48, 2.4, -y], [24, 0.3, 4])
    p = plans["NeighborhoodMall"]
    collider(p, "TenantDivider", [0, 5.8, 0], [0.8, 11.5, 48])
    fixture(p, "RetailShelf", -30, 0)
    fixture(p, "RetailFridge", -24, -17)
    fixture(p, "RetailCheckout", -9, 15)
    fixture(p, "RetailCart", -42, 25)
    collider(p, "BakeryCounter", [22, 2.3, -4], [27.5, 4.6, 3.7])
    return plans


def _floor(g, w, d):
    """One closed slab with an 8-stud UV grid, no hidden box per tile."""
    nx, ny = math.ceil(w / 8), math.ceil(d / 8)
    stride = nx + 1
    layer = stride * (ny + 1)
    vertices = [
        (x / nx * w - w / 2, y / ny * d - d / 2, z)
        for z in (0.2, 0.32)
        for y in range(ny + 1)
        for x in range(nx + 1)
    ]
    faces = []
    for y in range(ny):
        for x in range(nx):
            a = y * stride + x
            faces += [
                (a, a + stride, a + stride + 1, a + 1),
                (a + layer, a + layer + 1, a + stride + 1 + layer, a + stride + layer),
            ]
    perimeter = list(range(stride))
    perimeter += [y * stride + nx for y in range(1, ny + 1)]
    perimeter += [ny * stride + x for x in range(nx - 1, -1, -1)]
    perimeter += [y * stride for y in range(ny - 1, 0, -1)]
    faces += [
        (a, b, b + layer, a + layer) for a, b in zip(perimeter, perimeter[1:] + perimeter[:1])
    ]
    g.mesh(vertices, faces, "floorTile")


def _front(g, p):
    w, d = p["W"], p["D"]
    front = d / 2
    cuts = [-w / 2]
    for x, width in p["Doors"]:
        cuts += [x - width / 2, x + width / 2]
    cuts.append(w / 2)
    for a, b in zip(cuts, cuts[1:]):
        if any(abs((a + b) / 2 - x) < width / 2 - 0.01 for x, width in p["Doors"]):
            continue
        bays = max(1, math.ceil((b - a) / 7.5))
        for col in range(bays):
            lo, hi = a + col * (b - a) / bays, a + (col + 1) * (b - a) / bays
            x = (lo + hi) / 2
            # Frames form the front edge; panes are recessed behind a real return.
            g.box((x, front - 0.34, 5.02), (hi - lo - 0.2, 0.07, 9.12), "glass")
            if col == 0:
                g.box((lo + 0.075, front - 0.15, 5.23), (0.15, 0.48, 9.75), "dark")
            edge = hi - 0.075 if col == bays - 1 else hi
            g.box((edge, front - 0.15, 5.23), (0.15, 0.48, 9.75), "dark")
            g.box((x, front - 0.13, 3.4), (hi - lo - 0.3, 0.3, 0.12), "silver")
            g.box((x, front + 0.04, 0.47), (hi - lo, 0.55, 0.3), "stone")
            g.box((x, front - 0.15, 9.65), (hi - lo - 0.3, 0.48, 0.14), "dark")
        g.box(((a + b) / 2, front - 0.25, 10.8), (b - a, 0.65, 2.1), "cream")
    for door, width in p["Doors"]:
        for side in (-1, 1):
            # Parked leaves lie outside the nominal clear opening, including handles.
            x = door + side * (width / 2 + 0.13)
            g.box((x, front - 1.45, 5.1), (0.1, 2.8, 9.5), "glass")
            g.box((x + side * 0.07, front - 1.45, 5.1), (0.1, 2.8, 0.12), "silver")
            g.tube((x, front - 0.8, 3.9), (x, front - 0.8, 5.4), 0.055, "silver", 8)
            g.box((door + side * (width / 2 + 0.07), front - 0.17, 5.3), (0.14, 0.55, 10), "silver")
        g.box((door, front - 0.15, 11.05), (width, 0.5, 1.6), "cream")
        g.box((door, front - 0.75, 0.33), (width, 1.5, 0.02), "rubber")
    # Sign safe area is in front of this band, not on a copied logo texture.
    g.box((0, front - 0.2, 11.9), (w + 0.5, 0.7, 0.3), "dark")


def _ground_shell(g, p):
    w, d = p["W"], p["D"]
    _floor(g, w, d)
    g.box((0, -d / 2 + 0.5, 6.0725), (w, 1, 11.505), "cream")
    for side in (-1, 1):
        g.box((side * (w / 2 - 0.5), 0, 6.0725), (1, d, 11.505), "cream")
        g.box((side * (w / 2 - 1.08), 0, 1.2), (0.12, d - 1, 1.6), "wood")
    g.box((0, 0, 12), (w, d, 0.35), "cream")
    _front(g, p)
    # Made ceiling panels, with recessed service tracks instead of a blank roof underside.
    for y in (-d * 0.25, d * 0.25):
        g.box((0, y, 11.7), (w - 4, 0.2, 0.15), "dark")
        for x in (-w * 0.32, 0, w * 0.32):
            g.box((x, y, 11.52), (7.7, 1.2, 0.16), "metal")
            g.box((x, y, 11.41), (7.3, 0.95, 0.045), "lamp")


def _canopies(g, p, small):
    front = p["D"] / 2
    for x, width in p["Doors"]:
        canopy = width + (5 if small else 7)
        # Architectural brackets stay above circulation, with no extra ground posts.
        _soft_box(
            g, (x, front + 1.65, 12.45), (canopy, 5.5, 0.32), "roof" if small else "silver", 0.09
        )
        g.box(
            (x, front + 4.36, 12.33), (canopy - 0.3, 0.1, 0.26), "terracotta" if small else "teal"
        )
        for side in (-1, 1):
            xx = x + side * (canopy / 2 - 0.3)
            g.tube((xx, front + 0.08, 11.9), (xx, front + 3.7, 12.28), 0.07, "metal", 6)
        g.box((x, front + 1.5, 12.25), (width * 0.75, 0.65, 0.06), "lamp")


def _cassette(g, x, y, z, w, h, material, inset=False):
    if inset:
        _ring(
            g,
            (x - w / 2, x + w / 2, z, z + h),
            (x - w * 0.35, x + w * 0.35, z + 2.0, z + h - 1.35),
            y - 1.05,
            y,
            material,
            "silver",
        )
        _pane(g, x, y - 0.8, z + 2.0, w * 0.7 - 0.12, h - 3.43)
    else:
        # A folded section, not one box with a different color. Every quad is planar.
        a, b = x - w / 2, x + w / 2
        outline = [
            (a, z + 0.18),
            (b, z + 0.18),
            (b, z + h - 0.18),
            (a + 0.4, z + h - 0.18),
            (a, z + h - 0.58),
        ]
        _extrude(g, outline, y - 0.55, y, material)
        g.box((x, y + 0.025, z + 0.22), (w - 0.24, 0.05, 0.07), "metal")


def _volga_upper(g, Geometry, p):
    w, d, h = p["W"], p["D"], p["H"]
    g.box((0, -0.7, 27.05), (w - 3.0, d - 3.4, 29.75), "panelDark")
    # Large cassettes have real returns/shadow joints, with only a few glazed niches.
    cols = 14
    for col in range(cols):
        a = -w / 2 + col * w / cols
        b = -w / 2 + (col + 1) * w / cols
        if b > -6 and a < 25:
            continue
        for row in range(3):
            _cassette(
                g,
                (a + b) / 2,
                d / 2 + (0.24 if col % 3 else 0.65),
                13.0 + row * 9.35,
                b - a - 0.3,
                9.1,
                "terracotta" if (col, row) in ((1, 0), (4, 2), (11, 1)) else "ivoryStone",
                inset=row == 1 and col % 3 != 0,
            )
    # Tall central lantern preserves the established silhouette; upper floors stay closed.
    left, right = -6.0, 25.0
    for row in range(4):
        for col in range(5):
            x = left + (col + 0.5) * (right - left) / 5
            g.box((x, d / 2 + 0.45, 16.7 + row * 7.3), (5.97, 0.1, 7.08), "glass")
    for x in (left + i * 6.2 for i in range(6)):
        g.box((x, d / 2 + 0.65, 27.7), (0.16, 0.35, 29.2), "silver")
    for z in (13.1, 20.4, 27.7, 35, 42.3):
        g.box((9.5, d / 2 + 0.65, z), (31, 0.35, 0.16), "silver")
    _gable(g, left - 0.7, right + 0.7, 42, 51, d / 2 - 11, d / 2 + 0.8)
    # Intentional solid returns close the cropped cassette bays beside the lantern.
    for a, b in ((-w / 14, left), (right, -w / 2 + 10 * w / 14)):
        _cassette(g, (a + b) / 2, d / 2 + 0.24, 13, b - a - 0.18, 28.4, "ivoryStone")
    # Finished side elevations: recessed glazing and horizontal service courses.
    for side in (-1, 1):
        f = Geometry()
        for col in range(7):
            a, b = -d / 2 + col * d / 7, -d / 2 + (col + 1) * d / 7
            _cassette(
                f,
                (a + b) / 2,
                w / 2,
                13,
                b - a - 0.25,
                28.4,
                "panelDark" if col < 3 else "ivoryStone",
                inset=col in (2, 4),
            )
        _append(g, f, lambda x, y, z, s=side: (s * y, x, z))
    for y in (-d / 2 - 0.05, d / 2 + 0.6):
        g.box((0, y, 42), (w + 1, 0.6, 0.5), "silver")
    # Chamfered roof corners meet the inset core without a triangular shading warp.
    a, b, cut = (w + 1) / 2, (d + 0.5) / 2, 4
    _extrude(
        g,
        [
            (-a + cut, -b - 0.5),
            (a - cut, -b - 0.5),
            (a, -b + cut - 0.5),
            (a, b - cut - 0.5),
            (a - cut, b - 0.5),
            (-a + cut, b - 0.5),
            (-a, b - cut - 0.5),
            (-a, -b + cut - 0.5),
        ],
        41.7,
        42.3,
        "roof",
        2,
    )


def _small_upper(g, Geometry, p):
    w, d = p["W"], p["D"]
    g.box((0, -0.45, 17.55), (w - 2.6, d - 2.8, 10.7), "brick")
    for front in (-1, 1):
        f = Geometry()
        for col in range(12):
            a, b = -48 + col * 8, -48 + (col + 1) * 8
            _ring(
                f,
                (a + 0.05, b - 0.05, 12.3, 22.7),
                ((a + b) / 2 - 2.6, (a + b) / 2 + 2.6, 15.6, 19.9),
                23.2,
                24.05,
                "brick",
                "brickLight",
            )
            _pane(f, (a + b) / 2, 23.44, 15.6, 5.08, 4.22)
            _sill(f, (a + b) / 2, 24.1, 15.43, 5.6, "cream")
        for z in (12.35, 22.55):
            f.box((0, 24.12, z), (w + 0.8, 0.5, 0.25), "cream")
        _append(g, f, lambda x, y, z, s=front: (x, s * y, z))
    for side in (-1, 1):
        f = Geometry()
        for col in range(4):
            a, b = -24 + col * 12, -24 + (col + 1) * 12
            _cassette(f, (a + b) / 2, 48.05, 12.3, 11.85, 10.4, "brick", inset=True)
        _append(g, f, lambda x, y, z, s=side: (s * y, x, z))
    g.box((0, 0, 23), (w + 1, d + 1, 0.6), "roof")
    # A closed pitched lantern with true framed glazing at both ends.
    _gable(g, -20.5, 20.5, 23, 32, -15.5, 14.5)


def _service(g, p, small):
    w, d, h = p["W"], p["D"], p["H"]
    # Side and rear skins are outside the existing structural footprint/colliders.
    for side in (-1, 1):
        g.box(
            (side * (w / 2 + 0.06), 0, 5.91),
            (0.12, d - 0.3, 11.18),
            "brick" if small else "ivoryStone",
        )
        g.box((side * (w / 2 + 0.15), 0, 0.72), (0.12, d, 0.8), "stone")
    g.box((0, -d / 2 - 0.07, 5.91), (w, 0.14, 11.18), "brick" if small else "panelDark")
    for x in (-w * 0.37, w * 0.27):
        _soft_box(g, (x, -d / 2 - 0.2, 4.0), (4, 0.14, 7.3), "metal", 0.04)
        g.box((x + 1.35, -d / 2 - 0.31, 3.7), (0.12, 0.06, 0.65), "silver")
        g.box((x, -d / 2 - 0.29, 7.9), (5, 0.9, 0.15), "roof")
    for x in (-w * 0.12, w * 0.1):
        g.box((x, -d / 2 - 0.18, 4.0), (5, 0.1, 2.4), "dark")
        for z in (3.1, 3.5, 3.9, 4.3, 4.7):
            g.box((x, -d / 2 - 0.27, z), (4.7, 0.07, 0.12), "metal")
    for x in (-w / 2 + 0.8, w / 2 - 0.8):
        g.tube((x, -d / 2 - 0.35, 0.45), (x, -d / 2 - 0.35, h - 0.2), 0.12, "metal", 8)
    if not small:
        # An upper mechanical-service louver, not a high loading door or player entrance.
        g.box((w * 0.3, -d / 2 - 0.2, 18), (16, 0.2, 11.5), "dark")
        for z in range(13, 24):
            g.box((w * 0.3, -d / 2 - 0.33, z), (15.4, 0.12, 0.32), "metal")
    for x in (-w * 0.3, w * 0.3):
        g.box((x, -6, h + 1.6), (7, 6, 2.8), "metal")
        for y in (-8, -7, -6, -5, -4):
            g.box((x, y, h + 3.06), (5.8, 0.1, 0.08), "dark")


def _display(g, x, y, z, w=2.8):
    # A freestanding original electronics display, no copied UI/logo.
    _soft_box(g, (x, y, z + 0.96), (w, 0.2, 1.8), "dark", 0.05)
    g.box((x, y + 0.115, z + 0.99), (w - 0.25, 0.025, 1.5), "glassLight")
    g.tube((x, y, z + 0.1), (x, y, z + 0.23), 0.1, "silver", 6)
    g.box((x, y, z + 0.04), (1.25, 0.7, 0.08), "silver")


def _produce(g, x, y):
    _soft_box(g, (x, y, 1.65), (5.5, 2.9, 2.4), "wood", 0.12)
    for i in range(4):
        xx = x - 1.7 + i * 1.1
        g.box((xx, y, 2.9), (0.95, 2.6, 0.12), "dark")
        for dy in (-0.65, 0, 0.65):
            g.tube(
                (xx, y + dy, 2.97), (xx, y + dy, 3.2), 0.23, "olive" if i % 2 else "red", 8, 0.17
            )


def _volga_interior(g):
    # The market enclosure and all original runtime fixture coordinates remain fixed.
    g.box((-37, -24.8, 6.0725), (52, 0.6, 11.505), "cream")
    for x in (-62.8, -11.2):
        g.box((x, 5, 6.0725), (0.6, 60, 11.505), "cream")
        g.box((x + (0.36 if x < -37 else -0.36), 5, 1.3), (0.1, 59.5, 1.95), "wood")
    for y in (31, 27):
        _produce(g, -58, y)
    for z in (0.65, 0.85, 1.05):
        g.box((-14, 33, z), (1.6, 1.15, 0.15), "retailAccent")
    # Existing bistro counter, now with real toe kick, seams, prep and equipment.
    _soft_box(g, (9, 16, 1.85), (23, 3.2, 3.05), "terracotta", 0.13)
    g.box((9, 17.64, 1.15), (22.4, 0.08, 1.4), "dark")
    _soft_box(g, (9, 16, 3.5), (23.5, 3.5, 0.25), "stone", 0.07)
    for x in (1, 9, 17):
        g.box((x, 17.68, 2.7), (0.055, 0.05, 1.25), "wood")
    _soft_box(g, (-0.2, 15.5, 4.15), (2.3, 1.2, 1.05), "silver", 0.09)
    for x in (-0.8, 0.3):
        g.tube((x, 16.15, 3.9), (x, 16.4, 3.9), 0.1, "dark", 8)
    _display(g, 16, 16, 3.65, 1.8)
    for x in (3, 16):
        _table_set(g, x, 29)
    # Electronics tables preserve 24x4 existing collision footprints.
    for y in (10, 24):
        _soft_box(g, (48, y, 2.4), (24, 4, 0.25), "wood", 0.1)
        for x in (38.5, 57.5):
            g.box((x, y, 1.45), (0.3, 2.8, 1.65), "metal")
        for x in (39, 45, 51, 57):
            _display(g, x, y, 2.6)
    # Simple service wall unifies the kiosk-scale electronics area without new blockers.
    for x in (37, 43, 49, 55, 61):
        g.box((x, -36.85, 4.1), (4.3, 0.2, 6.1), "wood")
        _display(g, x, -36.61, 3.4, 2.8)


def _loaf(g, x, y, z):
    # Closed crowned loaf, never a copy of a branded packaged product.
    rings = [(-0.8, 0.15, 0.12), (-0.55, 0.42, 0.3), (0.55, 0.42, 0.3), (0.8, 0.15, 0.12)]
    n = 10
    vertices = [
        (
            x + math.cos(i * math.tau / n) * width,
            y + pos,
            z + 0.3 + math.sin(i * math.tau / n) * height,
        )
        for pos, width, height in rings
        for i in range(n)
    ]
    faces = [tuple(reversed(range(n))), tuple(range(3 * n, 4 * n))]
    faces += [
        (row * n + i, row * n + (i + 1) % n, (row + 1) * n + (i + 1) % n, (row + 1) * n + i)
        for row in range(3)
        for i in range(n)
    ]
    g.mesh(vertices, faces, "yellow", True)
    for offset in (-0.35, 0, 0.35):
        g.tube(
            (x - 0.2, y + offset - 0.06, z + 0.54),
            (x + 0.2, y + offset + 0.06, z + 0.54),
            0.022,
            "cream",
            5,
        )


def _small_interior(g):
    g.box((0, 0, 6.0725), (0.8, 48, 11.505), "cream")
    for side in (-1, 1):
        g.box((side * 0.46, 0, 1.3), (0.1, 47, 1.95), "wood")
    # Same bakery counter 22,4 / 27.5x3.7 envelope, with an actual display volume.
    _soft_box(g, (22, 4, 1.7), (27, 3.4, 2.7), "wood", 0.12)
    _soft_box(g, (22, 4, 3.2), (27.5, 3.7, 0.18), "stone", 0.05)
    g.box((22, 5.71, 4.24), (26.5, 0.07, 1.8), "glass")
    for side in (-1, 1):
        g.box((22 + side * 13.25, 4.1, 4.24), (0.07, 3.2, 1.8), "glass")
    for x in (9, 15.5, 22, 28.5, 35):
        g.box((x, 5.76, 4.24), (0.09, 0.16, 1.9), "silver")
    g.box((22, 4.1, 5.2), (27.2, 3.4, 0.1), "silver")
    for i in range(8):
        x = 11 + i * 3.2
        g.box((x, 4, 3.35), (2.6, 2.5, 0.08), "dark")
        _loaf(g, x, 4, 3.43)
    for x in (16, 32):
        _table_set(g, x, 16)
    # Rear bakery wall has storage/passthrough detail; no new playable rooms.
    for x in (9, 18, 27, 36):
        _soft_box(g, (x, -22.6, 2.3), (6.8, 1.4, 3.7), "metal", 0.05)
        g.box((x, -21.85, 3.25), (5.8, 0.09, 0.8), "glass")
    g.box((23, -23.31, 8.1), (38, 0.2, 2.2), "wood")
    for y in (-14, -8, -2, 4, 10, 16):
        g.box((23, y, 11.5), (43, 0.13, 0.35), "wood")


def mall(Geometry, name, p):
    g = Geometry()
    small = name == "NeighborhoodMall"
    _ground_shell(g, p)
    _canopies(g, p, small)
    (_small_upper if small else _volga_upper)(g, Geometry, p)
    _service(g, p, small)
    (_small_interior if small else _volga_interior)(g)
    return g.build(name)


def build(Geometry, root):
    """Replace quality_malls.build; pass a scratch root for isolated review."""
    plans = _plans()
    objects = [mall(Geometry, name, plans[name]) for name in NAMES]
    total = 0
    for obj in objects:
        obj.data.calc_loop_triangles()
        total += len(obj.data.loop_triangles)
        obj["Goal8OriginalMall"] = True
    if total > 16000:
        raise ValueError(f"Mall replacement {total} exceeds the 16000-triangle slice budget")
    path = root / "assets/plans"
    path.mkdir(parents=True, exist_ok=True)
    (path / "goal6-retail.json").write_text(json.dumps(plans, indent=2))
    target = root / "src/server/world"
    target.mkdir(parents=True, exist_ok=True)
    body = json.dumps(plans, separators=(",", ":"))
    (target / "RetailLayout.luau").write_text(
        "--!strict\n\n-- Generated from the original Blender retail plan.\n"
        'return game:GetService("HttpService"):JSONDecode(\n\t[==[' + body + "]==]\n)\n"
    )
    return objects
