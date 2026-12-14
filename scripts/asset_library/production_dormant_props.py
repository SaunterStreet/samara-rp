"""Original Goal8 architecture for every dormant legacy building family.

This is a replacement authoring module, never a rename of an active mesh.  The
17 source names, rounded packed bounds, +Y facade, +Z up, real passage and old
entrance positions are preserved.  No scene/export/runtime mutation occurs
outside build().  Atlas creation and canonical export belong to the caller.
"""

import math

from asset_library.production_housing import _append, _pane, _prism, _ring


PACKED_BOUNDS = {
    "Khrushchev5": ((-34.75, -15.75, 0), (34.75, 19.15, 53.8)),
    "Panel9": ((-28.75, -17.75, 0), (28.75, 21.15, 89)),
    "BrickHouse": ((-31.75, -16.75, 0), (31.75, 20.15, 53.8)),
    "ModernApartments": ((-24.5, -18.5, 0), (24.5, 22.5, 86.5)),
    "MerchantHouse": ((-26, -16, 0), (26, 19.3, 35.6)),
    "PostCorner": ((-29, -16, 0), (31, 18, 41)),
    "Grocery": ((-23, -14.5, 0), (23, 15.6, 20.9)),
    "Pizzeria": ((-24, -15, 0), (24, 18, 20.9)),
    "ShoppingHouse": ((-36, -20, 0), (36, 21.1, 31.9)),
    "CourtyardWing": ((-24, -12, 0), (24, 14.3, 26.3)),
    "TimberHouse": ((-17, -11, 0), (17, 13.3, 17.3)),
    "Pharmacy": ((-17, -12, 0), (17, 13.1, 20.9)),
    "Bakery": ((-20.9, -12, 0), (20.9, 15, 20.9)),
    "MerchantPassage": ((-26, -16, 0), (26, 16.7, 35.6)),
    "CourtyardHistoric": ((-33, -18.25, 0), (33, 18.25, 39.4)),
    "CourtyardCorner": ((-32.5, -18.75, 0), (32.5, 18.75, 58)),
    "CourtyardModern": ((-32.5, -18.75, 0), (32.5, 18.75, 52.25)),
}
NAMES = tuple(PACKED_BOUNDS)
PACKED_TRIANGLE_BUDGET = 77476


def _face(g, Geometry, callback, side=1, offset=0):
    detail = Geometry()
    callback(detail)
    _append(g, detail, lambda x, y, z: (x, offset + side * y, z))


def _window(g, x0, x1, y, z, pitch, wall, width=3.9, height=4.7,
            bottom=2.2, mullion=False, sill=False, trim="cream", light=False):
    """A wall opening, colored reveals, inset depth stop and selective framing."""
    x = (x0 + x1) / 2
    a, b, c, d = x - width / 2, x + width / 2, z + bottom, z + bottom + height
    _ring(g, (x0, x1, z, z + pitch), (a, b, c, d), y - .75, y, wall, trim)
    _pane(g, x, y - .57, c + .06, width - .12, height - .12, light)
    if mullion:
        g.box((x - width * .12, y - .42, (c + d) / 2), (.11, .12, height - .08), trim)
    if sill:
        _ledge(g, x, y + .03, c - .12, width + .42, trim)


def _ledge(g, x, y, z, width, material):
    # One closed folded sheet includes the drip edge in its section; no second
    # overlapping lip prism is needed for every repeated window.
    a, b, u, v = x - width / 2, x + width / 2, y - .24, y + .46
    g.mesh([(a, u, z), (b, u, z), (b, v, z - .06), (a, v, z - .06),
            (a, u, z + .16), (b, u, z + .16), (b, v, z + .04), (a, v, z + .04)],
           [(0, 3, 2, 1), (0, 1, 5, 4), (1, 2, 6, 5),
            (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)], material)


def _door(g, x, y, width=3.2, material="metal", top=7.2, bottom=.6):
    # The source leaf remains a closed scenery door, not a new gameplay entrance.
    _ring(g, (x - width / 2 - .46, x + width / 2 + .46, .2, top + .4),
          (x - width / 2, x + width / 2, bottom, top), y - .55, y, "cream", "stone")
    # The leaf lies ahead of the retained closed scenery wall/foundation, inside
    # the reveal frame. Burying it at y-.32 makes the old wall mask the door.
    g.box((x, y - .10, (top + bottom) / 2),
          (width - .10, .12, top - bottom), material)
    _pane(g, x, y - .015, top * .54, width - .55, top * .34, True)
    g.box((x + width * .28, y + .11, 3.2), (.10, .18, .8), "silver")
    g.box((x - width / 2 - .29, y + .04, 5.1), (.22, .10, .38), "dark")


def _canopy(g, x, y, end, width=7, z=8.0, material="roof"):
    # Visible folded sheet and two braces form the genuine front bound.
    start, edge = y - .12, end
    vertices = [(x - width / 2, start, z + .27), (x + width / 2, start, z + .27),
                (x + width / 2, edge, z), (x - width / 2, edge, z),
                (x - width / 2, start, z + .43), (x + width / 2, start, z + .43),
                (x + width / 2, edge, z + .16), (x - width / 2, edge, z + .16)]
    g.mesh(vertices, [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
                      (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], material)
    for sign in (-1, 1):
        g.tube((x + sign * (width / 2 - .35), y + .06, z - 1.2),
               (x + sign * (width / 2 - .35), edge - .18, z - .03), .06, "metal", 6)


def _balcony(g, x, y, z, width=5.6, depth=2.6, glazed=False):
    front = y + depth
    g.box((x, y + depth / 2, z), (width, depth, .22), "panel")
    # Solid low spandrel, two returns and actual rail above it; no forest of rods.
    g.box((x, front - .08, z + .66), (width, .16, 1.25), "panelDark")
    for side in (-1, 1):
        g.box((x + side * (width / 2 - .07), y + depth / 2, z + 1.3),
              (.14, depth, 2.6), "glass" if glazed else "metal")
    g.box((x, front - .08, z + 2.5), (width, .16, .12), "silver")
    g.box((x, front - .08, z + 1.87), (.07, .09, 1.2), "metal")
    if glazed:
        _pane(g, x, front - .10, z + 1.35, width - .32, 4.5)
        for dx in (-width / 4, width / 4):
            g.box((x + dx, front - .08, z + 3.6), (.09, .14, 4.5), "cream")
        g.box((x, y + depth / 2, z + 5.95), (width, depth, .14), "roof")


def _gable(g, cx, cy, width, depth, eave, rise, material="roof"):
    a, b = width / 2, depth / 2
    g.mesh([(cx - a, cy - b, eave), (cx + a, cy - b, eave),
            (cx + a, cy + b, eave), (cx - a, cy + b, eave),
            (cx - a, cy, eave + rise), (cx + a, cy, eave + rise)],
           [(0, 1, 5, 4), (4, 5, 2, 3), (0, 4, 3), (1, 2, 5), (0, 3, 2, 1)], material)


def _hip(g, width, depth, eave, top, ridge, cx=0, cy=0):
    a, b = width / 2, depth / 2
    g.mesh([(cx - a, cy - b, eave), (cx + a, cy - b, eave),
            (cx + a, cy + b, eave), (cx - a, cy + b, eave),
            (cx - ridge / 2, cy, top), (cx + ridge / 2, cy, top)],
           [(0, 1, 5, 4), (1, 2, 5), (2, 3, 4, 5), (3, 0, 4), (0, 3, 2, 1)], "roof")


def _vent(g, x, y, top, width=4, depth=3, height=2.4):
    g.box((x, y, top - height / 2), (width, depth, height), "metal")
    g.box((x, y + depth / 2 + .04, top - height / 2),
          (width - .5, .06, height - .4), "dark")
    for offset in (-.45, 0, .45):
        g.box((x, y + depth / 2 + .08, top - height / 2 + offset),
              (width - .7, .03, .055), "silver")


def _residence(Geometry, name, floors, width, depth, style):
    g = Geometry()
    pitch = 9.3 if floors == 9 else 9.7
    height = 2 + floors * pitch
    wall = {"panel": "panel", "brick": "brick", "plaster": "plaster"}[style]
    bays = 8 if width > 60 else 6
    doors = (-width * .27, width * .27)
    g.box((0, 0, .7), (width, depth, 1.4), "stone")
    g.box((0, 0, 1.7), (width, depth, .6), wall)
    for side in (-1, 1):
        def facade(f, facing=side):
            front = depth / 2
            for row in range(floors):
                z = 2 + row * pitch
                for col in range(bays):
                    a = -width / 2 + col * width / bays
                    b, x = a + width / bays, a + width / bays / 2
                    is_door = row == 0 and facing == 1 and min(abs(x - d) for d in doors) < 4.3
                    if is_door:
                        f.box((x, front - .38, z + pitch / 2), (width / bays, .75, pitch), wall)
                    else:
                        _window(f, a, b, front, z, pitch, wall,
                                mullion=facing == 1 and (col + row) % 3 == 0,
                                sill=facing == 1, trim="brickLight" if style == "brick" else "cream",
                                light=(row * bays + col) % 11 == 3)
                    if row > 0 and facing == 1 and col % 3 == 1:
                        _balcony(f, x, front, z + .35, depth=2.7, glazed=style == "panel")
                if style == "panel":
                    f.box((0, front + .035, z + .03), (width, .07, .06), "stone")
                if style == "brick" and row in (0, floors - 1):
                    f.box((0, front + .08, z + pitch - .12), (width, .16, .24), "brickLight")
            if facing == 1:
                for door in doors:
                    _door(f, door, front + .12)
                    _canopy(f, door, front, front + 4.15, z=7.9)
                    f.box((door, front + 1, .22), (6.4, 2.6, .44), "stone")
            else:
                for door in doors:
                    f.box((door, front + .03, 4), (2.7, .12, 6), "panelDark")
        _face(g, Geometry, facade, side)
    for side in (-1, 1):
        detail = Geometry()
        for row in range(floors):
            for col in range(2):
                a = -depth / 2 + col * depth / 2
                _window(detail, a, a + depth / 2, width / 2, 2 + row * pitch,
                        pitch, wall, width=4.2, mullion=False, trim="cream")
        _append(g, detail, lambda x, y, z, s=side: (s * y, x, z))
    g.box((0, 0, height + .3), (width + 1.5, depth + 1.5, .6), "roof")
    # Existing maximum height is the two genuinely modeled vent head caps.
    top = PACKED_BOUNDS[name][1][2]
    for x in (-width * .30, width * .25):
        _vent(g, x, -3, top, width=3.5, depth=3, height=3)
    for side in (-1, 1):
        g.tube((side * (width / 2 - .25), -depth / 2 + .15, 1),
               (side * (width / 2 - .25), -depth / 2 + .15, height), .09, "metal", 6)
    return g.build(name)


def _modern(Geometry):
    g = Geometry()
    g.box((0, 0, .6), (49, 37, 1.2), "stone")
    for row in range(8):
        inset = 3 if row > 5 else 0
        width, depth = 48 - inset * 2, 36 - inset * 2
        z = 1.2 + row * 10.3
        for side in (-1, 1):
            detail = Geometry()
            for col in range(6):
                a = -width / 2 + col * width / 6
                if row == 0 and col in (1, 4):
                    detail.box((a + width / 12, depth / 2 - .38, z + 5.15),
                               (width / 6, .75, 10.3), "panelDark")
                else:
                    _window(detail, a, a + width / 6, depth / 2, z, 10.3,
                            "cream" if col % 3 else "panelDark", width=5.1, height=6.6,
                            bottom=1.6, mullion=row % 2 == 0 and side == 1 and col in (1, 4),
                            light=(row + col) % 7 == 1)
                if side == 1 and row > 0 and col in (0, 5):
                    _balcony(detail, a + width / 12, depth / 2, z + .35,
                             width=6.2, depth=2, glazed=False)
            _append(g, detail, lambda x, y, h, s=side: (x, s * y, h))
        for side in (-1, 1):
            detail = Geometry()
            for col in range(2):
                a = -depth / 2 + col * depth / 2
                _window(detail, a, a + depth / 2, width / 2, z, 10.3, "cream",
                        width=5.2, height=6.6, bottom=1.6)
            _append(g, detail, lambda x, y, h, s=side: (s * y, x, h))
        g.box((0, 0, z + .12), (width + .6, depth + .6, .24), "stone")
    for x in (-13, 13):
        _door(g, x, 18.13, width=3.7, material="dark", top=8)
        _canopy(g, x, 18, 22.5, width=8.5, z=9.1)
    g.box((0, 0, 83.9), (42.8, 30.8, .6), "roof")
    _vent(g, 11, -7, 86.5, width=9, depth=6, height=2.3)
    for x in (-15, -5, 5):
        g.box((x, 11.8, 84.3), (5.5, 2.5, .8), "stone")
        g.box((x, 11.8, 84.73), (5.2, 2.2, .08), "olive")
    return g.build("ModernApartments")


def _arch_band(g, width, height, y0, y1, material="cream"):
    radius = width / 2
    spring = height - radius
    for i in range(16):
        a, b = i * math.pi / 16, (i + 1) * math.pi / 16
        inner_a = (math.cos(a) * radius, spring + math.sin(a) * radius)
        inner_b = (math.cos(b) * radius, spring + math.sin(b) * radius)
        outer_b = (math.cos(b) * (radius + .38), spring + math.sin(b) * (radius + .38))
        outer_a = (math.cos(a) * (radius + .38), spring + math.sin(a) * (radius + .38))
        _prism(g, [inner_a, inner_b, outer_b, outer_a], y0, y1, material)
    for side in (-1, 1):
        g.box((side * (radius + .19), (y0 + y1) / 2, spring / 2),
              (.38, y1 - y0, spring), material)


def _window_hood(g, x, y, bottom, width, height):
    # A real projecting masonry hood above a rectangular recessed aperture.
    # Retains the old historic rhythm without glazing pasted onto a core box.
    radius = width / 2 + .18
    z = bottom + height + .10
    for i in range(5):
        a, b = i * math.pi / 5, (i + 1) * math.pi / 5
        g.tube((x + math.cos(a) * radius, y + .24, z + math.sin(a) * radius),
               (x + math.cos(b) * radius, y + .24, z + math.sin(b) * radius),
               .11, "cream", 4)


def _historic(Geometry, name, width=50, passage=False, corner=False):
    g = Geometry()
    wall = "plaster" if corner else "brick"
    front = 15
    # Unlike the retired full-box facade, all main floors have actual reveals.
    for facing in (-1, 1):
        detail = Geometry()
        for row in range(3):
            z, pitch = (1, 11.4) if row == 0 else (12.4 + (row - 1) * 10.6, 10.6)
            for col in range(6):
                a = -width / 2 + col * width / 6
                b, x = a + width / 6, a + width / 12
                if passage and row == 0 and abs(x) < 8.5:
                    continue
                if not passage and row == 0 and col == 3:
                    detail.box((x, front - .4, z + pitch / 2), (width / 6, .8, pitch), wall)
                else:
                    _window(detail, a, b, front, z, pitch, wall,
                            width=4.8 if row == 0 else 4.1,
                            height=6.4 if row == 0 else 5.6,
                            bottom=1.5, mullion=facing == 1,
                            sill=True, trim="cream", light=(row + col) % 8 == 2)
                    if facing == 1 and row in (0, 2):
                        _window_hood(detail, x, front, z + 1.5,
                                     4.8 if row == 0 else 4.1,
                                     6.4 if row == 0 else 5.6)
                    if row > 0:
                        detail.box((x, front + .20, z + 7.6), (5.6, .40, .26), "cream")
        # Base and string courses are split around the through-passage.
        for z, height in ((.5, 1), (11.9, .48), (22.8, .36), (33.6, .8)):
            if passage and z < 12.2:
                for side in (-1, 1):
                    detail.box((side * (width / 4 + 2.5), front + .1, z),
                               ((width - 10) / 2, .5, height), "cream")
            else:
                detail.box((0, front + .1, z), (width + .8, .5, height), "cream")
        for x in (-width / 2 + .5, width / 2 - .5):
            detail.box((x, front + .25, 17), (.9, .7, 32), "cream")
        if passage:
            _arch_band(detail, 10, 12.2, front + .30, 16.7 if facing == 1 else 16)
            for sign in (-1, 1):
                detail.box((sign * (5 + width / 6) / 2, front - .38, 6.2),
                           (width / 6 - 5, .75, 12.4), wall)
        else:
            _door(detail, width / 12, front + .18, material="wood", top=8.5)
        _append(g, detail, lambda x, y, z, s=facing: (x, s * y, z))
    for side in (-1, 1):
        detail = Geometry()
        for row in range(3):
            for col in range(2):
                a = -15 + col * 15
                _window(detail, a, a + 15, width / 2, 1 + row * 10.9,
                        10.9, wall, width=3.8, height=5.7, bottom=2, sill=True)
        _append(g, detail, lambda x, y, z, s=side: (s * y, x, z))
    if passage:
        # A real vaulted opening: the underside follows the clear arch and the
        # flanking wings have no slab/low wall across the central ten studs.
        radius, spring = 5, 7.2
        for i in range(16):
            x0, x1 = -5 + i * 10 / 16, -5 + (i + 1) * 10 / 16
            z0 = spring + math.sqrt(max(0, radius * radius - x0 * x0))
            z1 = spring + math.sqrt(max(0, radius * radius - x1 * x1))
            _prism(g, [(x0, z0), (x1, z1), (x1, 12.5), (x0, 12.5)], -15, 15, wall)
        for side in (-1, 1):
            g.box((side * (width / 4 + 2.5), 0, .3), ((width - 10) / 2, 30, .6), "stone")
            g.box((side * 5.15, 0, 3.6), (.3, 30, 7.2), "cream")
        g.box((0, 0, 12.5), (10, 29.8, .12), "cream")
    else:
        g.box((0, 0, .35), (width, 30, .7), "stone")
    g.box((0, 0, 34.85), (width + 2, 32, .5), "roof")
    if corner:
        # An original faceted corner lantern. Each facet is a wall ring, not a
        # solid cylinder with glazing pasted in front of its opaque surface.
        for i in range(8):
            angle = i * math.tau / 8
            detail = Geometry()
            for row in range(3):
                _window(detail, -2.2, 2.2, 5.2, 1 + row * 10.6, 10.6,
                        "plaster", width=2.65, height=5.2, bottom=2.3, mullion=True)
            _append(g, detail, lambda x, y, z, a=angle:
                    (25 + x * math.cos(a) - y * math.sin(a),
                     12 + x * math.sin(a) + y * math.cos(a), z))
        g.tube((25, 12, 0), (25, 12, 1), 5.55, "stone", 16)
        g.tube((25, 12, 32.8), (25, 12, 34), 5.55, "cream", 16)
        g.tube((25, 12, 34), (25, 12, 35.2), 6, "cream", 16)
        g.tube((25, 12, 35.2), (25, 12, 41), 6, "roof", 16, top_radius=.08)
    elif not passage:
        _balcony(g, 0, 15, 12.2, width=9.4, depth=4.3)
        _canopy(g, width / 12, 15, 18.7, width=7.2, z=9.6)
    for x in (-width * .3, width * .25):
        # Raised caps stand above the roof membrane; no coplanar dark patches.
        g.box((x, -6, 35.35), (2.7, 3.2, .5), "metal")
    return g.build(name)


def _retail_counter(g, x, y, width=9, kind="grocer"):
    g.box((x, y, 2.6), (width, 3, 2.8), "wood")
    g.box((x, y, 4.08), (width + .25, 3.25, .16), "stone")
    if kind in ("bakery", "pizza"):
        # The display has genuinely transparent back/edges too; the residential
        # depth-stop pane would incorrectly occlude the pastries behind it.
        g.box((x, y + 1.56, 5.025), (width - .25, .07, 1.65), "glassLight")
        g.box((x, y + .3, 5.9), (width + .2, 2.7, .12), "silver")
        for i in range(4):
            g.box((x + (i - 1.5) * (width - 1.5) / 4, y + .6, 4.4),
                  (1.3, .8, .3), "yellow" if kind == "bakery" else "terracotta")
    else:
        g.box((x + width * .25, y + .5, 4.65), (1.6, .16, 1), "dark")
        g.box((x + width * .25, y + .6, 4.65), (1.35, .04, .74), "glassLight")


def _retail(Geometry, name, width, depth, kind, top=20.9):
    g = Geometry()
    height = 29 if kind == "mall" else 18
    front, door = depth / 2, width * .30
    accent = {"grocer": "olive", "pizza": "terracotta", "pharmacy": "teal",
              "bakery": "wood", "mall": "navy"}[kind]
    wall = "brickLight" if kind in ("bakery", "pizza") else "cream"
    g.box((0, 0, .6), (width + 2, depth + 2, 1.2), "stone")
    g.box((0, -depth / 2 + .4, (height + 1.2) / 2), (width, .8, height - 1.2), wall)
    # Both side returns have a service window, rear facade remains separately
    # authored, and a genuine open retail envelope reveals the fixed displays.
    for side in (-1, 1):
        detail = Geometry()
        for col in range(2):
            a = -depth / 2 + col * depth / 2
            _window(detail, a, a + depth / 2, width / 2, 1.2, height - 1.2,
                    wall, width=3.5 if kind != "mall" else 5,
                    height=4.5 if kind != "mall" else 7, bottom=5, sill=True)
        _append(g, detail, lambda x, y, z, s=side: (s * y, x, z))
    g.box((0, front - .35, 1.8), (width, .7, 1.2), "stone")
    g.box((0, front - .35, 15.5), (width, .7, 5), accent)
    count = 6 if width > 38 else 4
    span = width / count
    for col in range(count):
        x = -width / 2 + (col + .5) * span
        # A closed thin glass solid, with no opaque rear backing; actual fixed
        # shop displays remain visible through the Roblox Glass material role.
        g.box((x, front - .25, 7.6), (span - .3, .07, 10.3),
              "glassLight" if col % 3 == 1 else "glass")
        g.box((x - span / 2 + .08, front - .12, 7.6), (.16, .22, 10.4), "dark")
    _door(g, door, front + .30, width=3.8, material="dark", top=9)
    max_front = PACKED_BOUNDS[name][1][1]
    if kind in ("pizza", "bakery"):
        awning_width = 41.8
        for i in range(11):
            a = -awning_width / 2 + i * awning_width / 11
            _canopy(g, a + awning_width / 22, front, max_front,
                    width=awning_width / 11, z=12.1,
                    material="cream" if i % 2 else "terracotta" if kind == "pizza" else "wood")
        if kind == "bakery":
            for side in (-1, 1):
                g.box((side * 19.7, 13.7, 5.8), (.22, .22, 11.6), "wood")
    else:
        _canopy(g, door, front, max_front, width=7.5, z=10.1,
                material="metal" if kind == "mall" else accent)
    g.box((0, 0, height + .3), (width + 1.2, depth + 1.2, .6), "roof")
    for x in (-width * .28, width * .28):
        _vent(g, x, -4, top, width=5, depth=3.5, height=2.4)
    if kind == "mall":
        for col in range(8):
            a = -width / 2 + col * width / 8
            _window(g, a, a + width / 8, front, 18, 11, "cream",
                    width=5.4, height=6, bottom=1.5, mullion=True, sill=True)
    # Distinct fixtures, deliberately visible behind front glass, not repeated
    # arbitrary colored cubes presented as a finished business interior.
    if kind == "pharmacy":
        _retail_counter(g, -2, 2, width=13, kind=kind)
        for x in (-width * .27, width * .12):
            g.box((x, -depth / 2 + 1, 5.8), (6.5, 1.6, 8.7), "cream")
            for z in (2.4, 4.5, 6.6, 8.7):
                g.box((x, -depth / 2 + 1.9, z), (6.2, .3, .16), "silver")
                for i in range(3):
                    g.box((x + (i - 1) * 1.7, -depth / 2 + 1.6, z + .7),
                          (.8, .7, 1.2), "white" if i % 2 else "teal")
    elif kind == "pizza":
        _retail_counter(g, 1, 1, width=13, kind=kind)
        g.box((-12, -6, 3.7), (7, 6, 5), "brick")
        _gable(g, -12, -6, 7.6, 6.6, 6.2, 3.2, "brickLight")
        g.arch(-12, -2.64, 3.6, 3.6, 3.0, .15, "dark")
        g.tube((-12, -6, 8), (-12, -6, 14), .6, "metal", 8)
        for x in (-15, 15):
            g.box((x, 7, 4.1), (4.5, 3, .18), "wood")
            g.box((x, 7, 2.6), (.25, .35, 2.8), "dark")
    elif kind == "bakery":
        _retail_counter(g, -1, 3, width=14, kind=kind)
        g.box((-7, -7, 5.1), (6.3, 3, 7.8), "metal")
        for z in (3, 6.3):
            _pane(g, -7, -5.44, z, 5.3, 2.2)
            g.box((-7, -5.3, z + .3), (3.7, .10, .12), "silver")
        for z in (2.3, 4.5, 6.7):
            g.box((5, -depth / 2 + 2.2, z), (8, 2.5, .17), "wood")
            for x in (2, 4, 6, 8):
                g.box((x, -depth / 2 + 2.2, z + .25), (1.4, .8, .35), "yellow")
    else:
        _retail_counter(g, width * .10, 2, width=min(15, width * .4))
        for x in (-width * .30, 0, width * .26):
            for z in (2.3, 4.5, 6.7):
                g.box((x, -depth / 2 + 2.2, z), (7.5, 2.3, .16), "wood")
                for i in range(3):
                    g.box((x + (i - 1) * 2.2, -depth / 2 + 2.2, z + .6),
                          (1.2, 1.1, 1), "olive" if i % 2 else "terracotta")
        if kind == "mall":
            # Mezzanine floor with a real opening over the sales-floor centre.
            for side in (-1, 1):
                g.box((side * width * .32, -3, 17.7), (width * .30, depth - 4, .35), "panel")
    for x in (-width * .28, width * .22):
        g.tube((x, front - 6, 12), (x, front - 6, 16), .06, "dark", 6)
        g.box((x, front - 6, 11.9), (3.5, 1.5, .16), "lamp")
    return g.build(name)


def _wing(Geometry, timber=False):
    g = Geometry()
    name = "TimberHouse" if timber else "CourtyardWing"
    width, depth, height = (32, 20, 12) if timber else (46, 22, 21)
    wall, floors, pitch = ("teal", 1, 10.8) if timber else ("brick", 2, 9.9)
    g.box((0, 0, .7), (width, depth, 1.4), "stone")
    for side in (-1, 1):
        detail = Geometry()
        count = 3 if timber else 5
        for row in range(floors):
            for col in range(count):
                a = -width / 2 + col * width / count
                x = a + width / count / 2
                if side == 1 and row == 0 and abs(x - width * .36) < 4.2:
                    detail.box((x, depth / 2 - .38, 1.2 + pitch / 2),
                               (width / count, .75, pitch), wall)
                else:
                    _window(detail, a, a + width / count, depth / 2, 1.2 + row * pitch,
                            pitch, wall, width=3.8, height=5.1, bottom=1.4,
                            mullion=side == 1, sill=True, trim="wood" if timber else "cream")
        if side == 1:
            _door(detail, width * .36, depth / 2 + .22, material="wood", top=6.5)
            _canopy(detail, width * .36, depth / 2, PACKED_BOUNDS[name][1][1],
                    width=6, z=7.1)
        if timber:
            for z in range(2, 12):
                # Timber joints stop at real openings; never stripe across the
                # inset glass or the door leaf as an uncut full-width bar.
                holes = []
                for col in range(count):
                    x = -width / 2 + (col + .5) * width / count
                    is_door = side == 1 and abs(x - width * .36) < 4.2
                    if not is_door and 2.5 <= z <= 7.8:
                        holes.append((x - 2.12, x + 2.12))
                if side == 1 and z < 7:
                    holes.append((width * .36 - 2.1, width * .36 + 2.1))
                cursor = -width / 2
                for a, b in sorted(holes) + [(width / 2, width / 2)]:
                    if a > cursor:
                        detail.box(((cursor + a) / 2, depth / 2 + .035, z),
                                   (a - cursor, .07, .045), "wood")
                    cursor = max(cursor, b)
        _append(g, detail, lambda x, y, z, s=side: (x, s * y, z))
    for side in (-1, 1):
        detail = Geometry()
        for row in range(floors):
            for col in range(2):
                a = -depth / 2 + col * depth / 2
                _window(detail, a, a + depth / 2, width / 2, 1.2 + row * pitch,
                        pitch, wall, width=3.8, height=4.7, bottom=1.8, sill=True)
        _append(g, detail, lambda x, y, z, s=side: (s * y, x, z))
    g.box((0, 0, height - .15), (width, depth, .3), "cream")
    _gable(g, 0, 0, width + 2, depth + 2, height, 4)
    g.box((-width * .25, -3, height + 2.8), (2.2, 2.2, 5), "brick")
    for side in (-1, 1):
        g.box((side * (width / 2 - .25), depth / 2 + .12, height / 2),
              (.40, .30, height - .1), "wood" if timber else "cream")
    return g.build(name)


def _courtyard(Geometry, name):
    historic, corner = name == "CourtyardHistoric", name == "CourtyardCorner"
    width, depth, floors = (62, 28, 3) if historic else (64, 29, 5)
    pitch, base = 8.8, 3
    height = base + floors * pitch
    wall = "warm" if historic else "brickLight" if corner else "plaster"
    g = Geometry()
    g.box((0, 0, 1.4), (width, depth, 2.8), "stone")
    for side in (-1, 1):
        detail = Geometry()
        for row in range(floors):
            z = base + row * pitch
            for col in range(8):
                a = -width / 2 + col * width / 8
                x = a + width / 16
                if row == 0 and col in (2, 5):
                    detail.box((x, depth / 2 - .4, z + pitch / 2),
                               (width / 8, .8, pitch), wall)
                else:
                    _window(detail, a, a + width / 8, depth / 2, z, pitch, wall,
                            width=3.8 if historic else 4.2, height=4.7,
                            bottom=1.5, mullion=(row + col) % 3 == 0,
                            sill=historic, trim="cream", light=(row + col) % 13 == 5)
                if not historic and row > 0 and col in (1, 4, 6):
                    _balcony(detail, x, depth / 2, z + .2, width=5.7,
                             depth=4.25, glazed=not corner and col == 4)
            detail.box((0, depth / 2 + .035, z), (width, .07, .12), "cream")
        for x in (-width * .19, width * .19):
            _door(detail, x, depth / 2 + .18, material="wood" if historic else "dark",
                  top=7.5, bottom=1.3)
            _canopy(detail, x, depth / 2, PACKED_BOUNDS[name][1][1], width=7.2, z=7.9)
            detail.box((x, depth / 2 + 1.3, .4), (6.6, 2.8, .8), "stone")
        _append(g, detail, lambda x, y, z, s=side: (x, s * y, z))
    for side in (-1, 1):
        detail = Geometry()
        for row in range(floors):
            for col in range(2):
                a = -depth / 2 + col * depth / 2
                _window(detail, a, a + depth / 2, width / 2, base + row * pitch,
                        pitch, wall, width=3.5, height=4.7, bottom=1.5, sill=historic)
        _append(g, detail, lambda x, y, z, s=side: (s * y, x, z))
    if historic:
        _hip(g, 66, 30, height, 37.4, 42)
        for x in (-22, 22):
            g.box((x, -4, 35.4), (2.3, 2.3, 8), "brick")
        for x in (-14, 14):
            g.box((x, 6, 32.8), (5.4, 4.8, 5), "warm")
            _gable(g, x, 6, 6.2, 5.4, 35.3, 1.8)
            _pane(g, x, 8.48, 31.5, 3.8, 2.8, True)
    else:
        g.box((0, 0, height + .30), (65, 30, .6), "roof")
        for side in (-1, 1):
            g.box((0, side * 14.5, height + .85), (64.6, .2, 1.2), wall)
        g.box((-14, -3, height + 2.6), (8, 7, 4.5), wall)
        g.box((-14, -3, height + 5), (9, 8, .5), "roof")
        _pane(g, -14, .56, height + 1.2, 5.8, 2.8)
        if corner:
            g.box((25, 7, height + 2), (12, 13, 4), "brickLight")
            _hip(g, 14, 14, height + 4, 58, 1.8, cx=25, cy=7)
            _pane(g, 25, 13.58, height + 1, 6, 2.5, True)
    return g.build(name)


def build(Geometry):
    objects = [
        _residence(Geometry, "Khrushchev5", 5, 68, 30, "plaster"),
        _residence(Geometry, "Panel9", 9, 56, 34, "panel"),
        _residence(Geometry, "BrickHouse", 5, 62, 32, "brick"),
        _modern(Geometry),
        _historic(Geometry, "MerchantHouse"),
        _historic(Geometry, "PostCorner", width=56, corner=True),
        _retail(Geometry, "Grocery", 44, 27, "grocer"),
        _retail(Geometry, "Pizzeria", 46, 28, "pizza"),
        _retail(Geometry, "ShoppingHouse", 70, 38, "mall", top=31.9),
        _wing(Geometry),
        _wing(Geometry, True),
        _retail(Geometry, "Pharmacy", 32, 22, "pharmacy"),
        _retail(Geometry, "Bakery", 28, 22, "bakery"),
        _historic(Geometry, "MerchantPassage", passage=True),
        _courtyard(Geometry, "CourtyardHistoric"),
        _courtyard(Geometry, "CourtyardCorner"),
        _courtyard(Geometry, "CourtyardModern"),
    ]
    assert tuple(obj.name for obj in objects) == NAMES
    packed_total = 0
    for obj in objects:
        obj["ProductionDormantStyle"] = "Goal8OriginalRevealArchitecture_v1"
        obj.data.calc_loop_triangles()
        bounds = tuple(tuple(round(f(v.co[k] for v in obj.data.vertices), 2)
                             for k in range(3)) for f in (min, max))
        assert bounds == PACKED_BOUNDS[obj.name], (obj.name, bounds, PACKED_BOUNDS[obj.name])
        # This matches the exporter's quantized-degenerate removal, without
        # writing any packed files or importing the full export generator.
        from mathutils import Vector
        packed = 0
        for tri in obj.data.loop_triangles:
            a, b, c = [Vector(tuple(round(k, 2) for k in obj.data.vertices[i].co))
                       for i in tri.vertices]
            packed += (b - a).cross(c - a).length > .00001
        assert packed < 24000, (obj.name, packed)
        packed_total += packed
    assert packed_total <= PACKED_TRIANGLE_BUDGET, packed_total
    return objects
