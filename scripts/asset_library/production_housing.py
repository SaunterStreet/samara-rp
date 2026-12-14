# -*- coding: utf-8 -*-
"""Original residential architecture; replace, never append to quality_housing.

Blender +Y is the front, +Z is up; one unit is one stud. Fixed body footprints,
door anchors and the PanelFive passage match ResidentialSpaces. Windows are
recesses in the facade solids, not rectangles pasted onto a full outside box.
No imported geometry, photographs, brands or runtime/physics changes.
"""

import math

NAMES = (
    "PanelFive", "PanelNine", "BrickCourt", "ModernCourt",
    "HistoricCourt", "PrivateDuplex",
)
DOORS = (-11.78, 11.78)
PASSAGE = (-15.78, -7.78)


def _append(target, source, transform):
    first = len(target.faces)
    target.mesh([transform(*v) for v in source.vertices], source.faces, "cream")
    target.materials[first:] = source.materials
    target.smooth[first:] = source.smooth


def _face(target, Geometry, facing, callback):
    detail = Geometry()
    callback(detail)
    _append(target, detail, lambda x, y, z: (x, facing * y, z))


def _prism(g, polygon, y0, y1, material):
    """Closed constant-depth polygon; all authored surfaces remain planar."""
    count = len(polygon)
    vertices = [(x, y, z) for y in (y0, y1) for x, z in polygon]
    faces = [tuple(reversed(range(count))), tuple(range(count, count * 2))]
    faces += [(i, (i + 1) % count, (i + 1) % count + count, i + count)
              for i in range(count)]
    g.mesh(vertices, faces, material)


def _ring(g, outer, inner, y0, y1, material, reveal="cream"):
    """One watertight wall segment with an actual rectangular aperture."""
    x0, x1, z0, z1 = outer
    a, b, c, d = inner
    outline = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
    hole = [(a, c), (b, c), (b, d), (a, d)]
    vertices = [(x, y, z) for y in (y0, y1) for x, z in outline + hole]
    faces = []
    mats = []
    for k in range(4):
        n = (k + 1) % 4
        faces.extend(((k, n, n + 4, k + 4),
                      (k + 8, k + 12, n + 12, n + 8),
                      (k, k + 8, n + 8, n),
                      (k + 4, n + 4, n + 12, k + 12)))
        mats.extend((material, material, material, reveal))
    first = len(g.faces)
    g.mesh(vertices, faces, material)
    g.materials[first:] = mats


def _pane(g, x, y, z, width, height, light=False):
    # Front is glazing, the enclosed rear/sides are dark. A transparent Roblox
    # pane therefore has an opaque depth stop rather than exposing the core box.
    first = len(g.faces)
    g.box((x, y, z + height / 2), (width, .09, height), "dark")
    g.materials[first + 3] = "glassLight" if light else "glass"


def _sill(g, x, y, z, width, material="cream"):
    # Folded/wedge section sheds water; no weighted normals or warped quads.
    vertices = [(x - width / 2, y - .25, z), (x + width / 2, y - .25, z),
                (x + width / 2, y + .46, z - .04), (x - width / 2, y + .46, z - .04),
                (x - width / 2, y - .25, z + .18), (x + width / 2, y - .25, z + .18),
                (x + width / 2, y + .46, z + .06), (x - width / 2, y + .46, z + .06)]
    g.mesh(vertices, [(0, 3, 2, 1), (0, 1, 5, 4), (1, 2, 6, 5),
                      (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)], material)
    g.box((x, y + .46, z - .06), (width, .06, .1), material)


def _bay(g, x0, x1, y, z0, pitch, material, width=4.25, height=4.7,
         bottom=2, light=False, mullion=True, sill=True, decorated=False):
    x = (x0 + x1) / 2
    hole = (x - width / 2, x + width / 2, z0 + bottom, z0 + bottom + height)
    _ring(g, (x0 + .035, x1 - .035, z0 + .035, z0 + pitch - .035),
          hole, y - .85, y, material,
          "cream" if material not in ("brick", "brickLight") else "brickLight")
    _pane(g, x, y - .64, hole[2], width - .12, height - .08, light)
    if mullion:
        g.box((x - width * .14, y - .52, hole[2] + height / 2),
              (.13, .14, height - .1), "cream")
    if sill:
        _sill(g, x, y + .04, hole[2] - .12, width + .45)
    if decorated:
        for dx in (-width / 2 - .19, width / 2 + .19):
            g.box((x + dx, y + .12, hole[2] + height / 2),
                  (.26, .36, height + .36), "cream")
        # Three stepped cornice courses with square, deliberately hard edges.
        for dz, extra, depth in ((.12, .8, .32), (.34, 1.0, .46)):
            g.box((x, y + depth / 2, hole[3] + dz),
                  (width + extra, depth, .18), "cream")


def _closed_door(g, x, y, material="metal", wide=False):
    width = 3.5 if not wide else 4.0
    g.box((x, y - .14, 3.65), (width + .45, .3, 7.1), "dark")
    g.box((x, y + .015, 3.6), (width, .12, 6.8), material)
    _pane(g, x, y + .1, 3.7, width - .65, 2.35)
    for dx in (-width / 2 - .13, width / 2 + .13):
        g.box((x + dx, y + .1, 3.65), (.19, .26, 7.2), "cream")
    g.box((x, y + .1, 7.2), (width + .45, .26, .2), "cream")
    g.box((x + width * .32, y + .21, 3.1), (.1, .13, .85), "silver")
    g.box((x - width * .27, y + .19, 4.85), (.2, .06, .3), "dark")


def _canopy(g, x, y, style="panel", open_passage=False):
    width = 8.8 if open_passage else 7.5
    front = y + 2.55
    if style == "historic":
        # Shallow folded metal mansard, with a crest rather than a flat shelf.
        g.mesh([(x - width / 2, y - .15, 8.4), (x + width / 2, y - .15, 8.4),
                (x + width / 2, front, 7.75), (x - width / 2, front, 7.75),
                (x - width / 2, y - .15, 8.62), (x + width / 2, y - .15, 8.62),
                (x + width / 2, front, 7.96), (x - width / 2, front, 7.96)],
               [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
                (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], "roof")
    else:
        g.box((x, y + 1.15, 8.9), (width, 2.8, .22), "roof")
        g.box((x, front, 8.72), (width, .12, .42),
              "teal" if style == "modern" else "metal")
    for dx in (-width / 2 + .15, width / 2 - .15):
        g.tube((x + dx, y + .07, 7.2),
               (x + dx, y + 2.2, 8.65 if style != "historic" else 8.02),
               .065, "metal", 6)
    # An opaque emissive soffit, not a screenshot-only area light.
    g.box((x, y + .45, 8.72 if style != "historic" else 8.18),
          (1.6, .6, .06), "lamp")
    g.box((x + width / 2 + .6, y + .08, 6.4), (1.15, .13, .8), "navy")
    g.box((x + width / 2 + .6, y + .16, 6.4), (.65, .025, .11), "white")


def _balcony(g, x, y, z, style="panel", width=5.5, depth=2.15):
    g.box((x, y + depth / 2, z), (width + .35, depth + .3, .22), "panel")
    material = "glass" if style == "modern" else "panelDark"
    if style == "brick":
        # Light metal guard, open intervals, no solid concrete balcony tub.
        for dx in (-width / 2, width / 2):
            g.box((x + dx, y + depth / 2, z + 1.35), (.1, depth, 2.7), "metal")
        for i in range(9):
            g.box((x - width / 2 + i * width / 8, y + depth, z + 1.4),
                  (.055, .07, 2.7), "metal")
    else:
        g.box((x, y + depth, z + 1.38), (width, .14, 2.65), material)
        for dx in (-width / 2, width / 2):
            g.box((x + dx, y + depth / 2, z + 1.4),
                  (.13, depth, 2.65), "cream" if style == "panel" else "metal")
        if style == "panel":
            for dx in (-width * .25, width * .25):
                g.box((x + dx, y + depth + .1, z + 1.4), (.055, .09, 2.55), "silver")
    g.box((x, y + depth, z + 2.8), (width + .1, .16, .11), "silver")


def _drain(g, x, y, top, material="metal"):
    g.tube((x, y, .8), (x, y, top - .5), .1, material, 6)
    g.tube((x, y, .8), (x, y + .35, .35), .1, material, 6)
    for z in (3, top * .45, top * .8):
        g.box((x, y - .1, z), (.35, .3, .16), material)


def _roof(g, top, width=62, depth=28, wall="panel", access_x=-11.78):
    g.box((0, 0, top + .12), (width + .35, depth + .35, .24), "roof")
    for y in (-depth / 2, depth / 2):
        g.box((0, y, top + .65), (width + .25, .28, 1.1), wall)
        g.box((0, y, top + 1.25), (width + .6, .52, .12), "metal")
    for x in (-width / 2, width / 2):
        g.box((x, 0, top + .65), (.28, depth, 1.1), wall)
        g.box((x, 0, top + 1.25), (.52, depth + .35, .12), "metal")
    g.box((access_x, 0, top + 1.5), (6.8, 6.5, 3), "panelDark")
    g.box((access_x, 0, top + 3.1), (7.1, 6.8, .22), "roof")
    g.box((access_x, 3.29, top + 1.3), (2.4, .14, 2.3), "metal")
    for x in (-25, 24):
        g.box((x, -4.5, top + .8), (1.4, 1.7, 1.5), "brickLight")
        g.box((x, -4.5, top + 1.65), (1.7, 2, .18), "metal")
    for x in (-30.7, 30.7):
        _drain(g, x, -14.55, top)


def _passage(g):
    # Exact public collision/visual corridor, full route remains clear.
    g.box((-11.78, 0, .13), (8, 28, .26), "floorTile")
    g.box((-11.78, 0, 9.45), (8, 28, .22), "cream")
    for x in (-15.68, -7.88):
        g.box((x, 0, .6), (.16, 28, .7), "panelDark")
        g.box((x, 0, 5.5), (.1, 28, .07), "cream")
    for y in (-8, 7):
        g.box((-7.9, y, 3.6), (.11, 3.4, 6.5), "wood")
        g.box((-8.02, y - 1.2, 3.3), (.15, .18, .14), "silver")
        for dy in (-1.8, 1.8):
            g.box((-8.0, y + dy, 3.65), (.18, .14, 6.8), "cream")
    for col in range(4):
        for row in range(2):
            y = -6 + col * 1.25
            z = 4 + row * .85
            g.box((-15.52, y, z), (.22, 1.08, .65), "metal")
            g.box((-15.39, y, z + .08), (.03, .65, .05), "dark")
            g.box((-15.39, y + .36, z - .13), (.04, .08, .08), "silver")
    g.box((-15.45, 8.4, 3.6), (.35, 2.8, 2.1), "metal")
    for z in (3.15, 3.45, 3.75, 4.05):
        g.box((-15.24, 8.4, z), (.04, 2.2, .06), "dark")
    for y in (-10, 0, 10):
        g.box((-11.78, y, 9.25), (2.5, .6, .12), "lamp")
    g.box((-15.35, 10.8, 1.5), (.45, 3.4, 1.75), "cream")
    for y in (9.4, 10, 10.6, 11.2, 11.8):
        g.box((-15.07, y, 1.5), (.1, .13, 1.55), "panelDark")


def _end_windows(g, Geometry, floors, pitch, top, wall, kind="panel"):
    for side in (-1, 1):
        detail = Geometry()
        # Distinct serviced end, not a blank wall or copied front elevation.
        for row in range(floors):
            z = 1 + row * pitch
            for a, b in ((-14, 0), (0, 14)):
                _bay(detail, a, b, 31, z, pitch, wall,
                     width=3.7 if kind != "historic" else 3.8,
                     height=4.7 if kind != "historic" else 5.3,
                     light=(row % 4 == 1), decorated=kind == "historic",
                     sill=kind != "panelNine", mullion=kind != "panelNine")
        if kind == "brick":
            for u in (-12.8, 12.8):
                detail.box((u, 31.18, top / 2), (.5, .5, top), "brickLight")
        if kind == "panelNine":
            detail.box((0, 31.18, top / 2), (2.5, .25, top - 1), "stone")
            for row in range(floors):
                detail.box((0, 31.35, 3.2 + row * pitch), (1.35, .14, .75), "metal")
                for dz in (-.2, 0, .2):
                    detail.box((0, 31.44, 3.2 + row * pitch + dz), (1.1, .04, .04), "dark")
        _append(g, detail, lambda x, y, z, s=side: (s * y, x, z))


def _panel(Geometry, nine=False):
    name = "PanelNine" if nine else "PanelFive"
    floors, pitch = (9, 8.2) if nine else (5, 8.4)
    top = 1 + floors * pitch
    wall = "panelDark" if nine else "panel"
    g = Geometry()
    if nine:
        g.box((0, 0, (top + 1) / 2), (60.3, 26, top - 1), wall)
        g.box((0, 0, .5), (62.3, 28.3, 1), "stone")
    else:
        for lo, hi in ((-30.15, PASSAGE[0]), (PASSAGE[1], 30.15)):
            g.box(((lo + hi) / 2, 0, 4.9), (hi - lo, 26, 9.4), wall)
        for lo, hi in ((-31, PASSAGE[0]), (PASSAGE[1], 31)):
            g.box(((lo + hi) / 2, 0, .5), (hi - lo, 28.3, 1), "stone")
        g.box((0, 0, (top + 9.6) / 2), (60.3, 26, top - 9.6), wall)
        _passage(g)

    def facade(f):
        for row in range(floors):
            z = 1 + row * pitch
            for col in range(8):
                x0 = -31 + col * 7.75
                x1 = x0 + 7.75
                if not nine and row == 0:
                    if col == 1:
                        x1 = PASSAGE[0]
                    elif col == 3:
                        x0 = PASSAGE[1]
                if row == 0 and col in (2, 5):
                    if nine or col == 5:
                        f.box(((x0 + x1) / 2, 13.58, z + pitch / 2),
                              (7.68, .84, pitch - .07), wall)
                    continue
                _bay(f, x0, x1, 14, z, pitch,
                     "warm" if not nine and col in (2, 5) else wall,
                     height=4.8, light=(row * 8 + col) % 11 == 3,
                     sill=not nine)
            if row:
                if nine:
                    # Two continuous glazed loggia banks with actual sidewalls.
                    for x in (-19.375, 19.375):
                        f.box((x, 15.2, z), (6.2, 2.7, .22), "cream")
                        for dx in (-3, 3):
                            f.box((x + dx, 15.1, z + pitch / 2),
                                  (.19, 2.3, pitch - .2), "panel")
                        _pane(f, x, 16.37, z + .35, 5.8, pitch - .7,
                              light=row % 3 == 1)
                        for dx in (-2.95, 0, 2.95):
                            f.box((x + dx, 16.5, z + pitch / 2),
                                  (.1, .13, pitch - .15), "cream")
                        f.box((x, 16.5, z + 2.7), (6, .13, .12), "cream")
                else:
                    for x in (-19.375, 19.375):
                        _balcony(f, x, 14, z + .35, width=5.6)
            if not nine and row == 0:
                for lo, hi in ((-31, PASSAGE[0]), (PASSAGE[1], 31)):
                    f.box(((lo + hi) / 2, 14.03, z),
                          (hi - lo, .08, .07), "stone")
            else:
                f.box((0, 14.03, z), (62, .08, .07), "stone")
        # Stair axes use narrow half-level glazing and their own vertical rhythm.
        for x in DOORS:
            for row in range(1, floors):
                z = 1 + row * pitch
                f.box((x, 14.035, z + 1), (6.2, .09, .75),
                      "panel" if nine else "warm")
        for x in DOORS:
            if not nine and x < 0:
                # Jambs lie outside the original 8-stud clear span.
                for dx in (-4.1, 4.1):
                    f.box((x + dx, 14.03, 4.8), (.18, .38, 9.4), "cream")
                # Open leaf is against the left wall, not across the route.
                f.box((x - 3.84, 12.15, 4.2), (.12, 3.3, 7.8), "glass")
                _canopy(f, x, 14.05, open_passage=True)
            else:
                _closed_door(f, x, 14.05)
                _canopy(f, x, 14.05)
        # Plinth grilles are placed between entrance paths.
        for x in (-27, -3.5, 4.2, 27):
            f.box((x, 14.08, .65), (2.2, .14, .5), "dark")
            for dx in (-.7, 0, .7):
                f.box((x + dx, 14.18, .65), (.06, .05, .45), "metal")

    for facing in (-1, 1):
        _face(g, Geometry, facing, facade)
    _end_windows(g, Geometry, floors, pitch, top, wall,
                 "panelNine" if nine else "panel")
    _roof(g, top, wall=wall)
    return g.build(name)


def _brick(Geometry):
    g = Geometry()
    floors, pitch, top = 5, 8.8, 45
    g.box((0, 0, (top + 1) / 2), (60.3, 26, top - 1), "brick")
    g.box((0, 0, .5), (62.4, 28.4, 1), "stone")

    def facade(f):
        for row in range(floors):
            z = 1 + row * pitch
            for col in range(8):
                x0 = -31 + col * 7.75
                x = x0 + 3.875
                if row == 0 and col in (2, 5):
                    f.box((x, 13.55, z + pitch / 2), (7.75, .9, pitch), "brick")
                    continue
                _bay(f, x0, x0 + 7.75, 14, z, pitch, "brick",
                     width=4.35, height=5.1, bottom=1.8,
                     light=(col + row) % 7 == 2)
                # Keyed soldier-course lintel, not uniform plaster window boxes.
                f.box((x, 14.1, z + 7.1), (4.8, .25, .42), "brickLight")
                f.box((x, 14.22, z + 7.14), (.5, .3, .65), "cream")
                if row and col in (1, 6):
                    _balcony(f, x, 14, z + .25, "brick", width=5.7)
            f.box((0, 14.11, z + .45), (62.2, .26, .13), "brickLight")
        for x in (-30.6, 0, 30.6):
            f.box((x, 14.1, top / 2), (.55, .36, top - 1), "brickLight")
        for x in DOORS:
            _closed_door(f, x, 14.05, "wood")
            _canopy(f, x, 14.05, "historic")
        # Surface-mounted service gas line follows the building, above doors.
        f.tube((-30.4, 14.45, 9.65), (30.4, 14.45, 9.65), .07, "yellow", 6)
        f.tube((-30.4, 14.45, 1.7), (-30.4, 14.45, 9.65), .07, "yellow", 6)
        for x, row in ((-26.8, 2), (26.8, 3)):
            f.box((x, 14.46, 3.4 + row * pitch), (2, .85, 1.25), "cream")
            for dz in (-.35, -.12, .12, .35):
                f.box((x, 14.91, 3.4 + row * pitch + dz), (1.65, .04, .05), "metal")
        for z, width, projection in ((top - .65, 62.5, .38), (top - .22, 62.9, .55)):
            f.box((0, 14.1, z), (width, projection, .22), "cream")

    for facing in (-1, 1):
        _face(g, Geometry, facing, facade)
    _end_windows(g, Geometry, floors, pitch, top, "brick", "brick")
    # Low hipped service roof distinguishes the brick slab from both panel
    # families, while keeping the existing footprint and ~48.2-stud height.
    _hip(g, 0, 0, 63, 29.6, top + .1, 3, ridge=22)
    for facing in (-1, 1):
        g.tube((-31.15, facing * 14.7, 45.15),
               (31.15, facing * 14.7, 45.15), .1, "metal", 6)
    for x in (-30.7, 30.7):
        _drain(g, x, -14.55, top)
    for x in (-24, 23):
        g.box((x, -3.2, 46.75), (1.6, 1.9, 2.6), "brickLight")
        g.box((x, -3.2, 48.14), (1.9, 2.2, .14), "metal")
    return g.build("BrickCourt")


def _hip(g, cx, cy, width, depth, base, rise, material="roof", ridge=None):
    a, b = width / 2, depth / 2
    ridge = max(0, a - b * .6) if ridge is None else ridge
    vertices = [(cx - a, cy - b, base), (cx + a, cy - b, base),
                (cx + a, cy + b, base), (cx - a, cy + b, base),
                (cx - ridge, cy, base + rise), (cx + ridge, cy, base + rise)]
    g.mesh(vertices, [(0, 1, 5, 4), (1, 2, 5), (2, 3, 4, 5),
                      (3, 0, 4), (3, 2, 1, 0)], material)


def _historic(Geometry):
    g = Geometry()
    floors, pitch, top = 3, 9.5, 29.5
    g.box((0, 0, (top + 1) / 2), (60.3, 26, top - 1), "warm")
    g.box((0, 0, .5), (62.5, 28.6, 1), "stone")

    def facade(f):
        for row in range(floors):
            z = 1 + row * pitch
            for col in range(8):
                x0 = -31 + col * 7.75
                x = x0 + 3.875
                if row == 0 and col in (2, 5):
                    f.box((x, 13.55, z + pitch / 2), (7.75, .9, pitch), "warm")
                    continue
                _bay(f, x0, x0 + 7.75, 14, z, pitch, "warm",
                     width=5.4 if row == 0 else 4.3,
                     height=6.15 if row == 0 else 5.35,
                     bottom=1.25 if row == 0 else 1.9,
                     decorated=row > 0, light=(col + row) % 6 == 2)
                if row == 0:
                    f.box((x, 14.11, 8.45), (6.35, .28, .55), "navy")
                else:
                    # Alternating pediment/flat lintel rhythm, original profile.
                    if col % 2 == 0:
                        _prism(f, [(x - 2.7, z + 7.85), (x + 2.7, z + 7.85),
                                   (x, z + 8.65)], 14.07, 14.39, "cream")
                    else:
                        f.box((x, 14.25, z + 7.95), (5.5, .55, .17), "cream")
            if row == 0:
                # Original rustication courses, not a copied merchant facade.
                for band in (1.25, 3.25, 5.25, 7.25):
                    for x in (-30.5, -15.5, 0, 15.5, 30.5):
                        f.box((x, 14.12, band), (.65, .26, .65), "cream")
        for x in (-30.65, -15.5, 0, 15.5, 30.65):
            f.box((x, 14.13, 19.1), (.48, .32, 19.7), "cream")
            f.box((x, 14.23, 28.7), (.85, .46, .45), "cream")
        for x in DOORS:
            _closed_door(f, x, 14.05, "wood", wide=True)
            _canopy(f, x, 14.05, "historic")
        for z, depth, h in ((.95, .45, .35), (10.2, .5, .28),
                            (28.6, .45, .22), (29, .7, .24), (29.4, .95, .28)):
            f.box((0, 14.08, z), (63.1, depth, h), "cream")
        for x in (-30.75, 30.75):
            _drain(f, x, 14.72, top, "metal")
        f.tube((-31.1, 14.72, 29.65), (31.1, 14.72, 29.65), .11, "metal", 8)

    for facing in (-1, 1):
        _face(g, Geometry, facing, facade)
    _end_windows(g, Geometry, floors, pitch, top, "warm", "historic")
    for side in (-1, 1):
        for z in (1, 10.2, 29):
            g.box((side * 31.12, 0, z), (.45, 28.7, .3), "cream")
    _hip(g, 0, 0, 63.6, 29.8, top + .15, 7.5, ridge=22.7)
    for x in (-22, 22):
        g.box((x, -3.5, 33.45), (1.5, 1.85, 6.8), "brick")
        g.box((x, -3.5, 36.95), (1.85, 2.2, .2), "metal")
    # Low attic dormers have closed pitched caps and inset, framed windows.
    for x in (-19.5, 0, 19.5):
        for facing in (-1, 1):
            g.box((x, facing * 9.5, 31.65), (3.5, 2.9, 2.4), "warm")
            _hip(g, x, facing * 9.5, 4, 3.5, 32.9, .9, ridge=1.1)
            detail = Geometry()
            _pane(detail, x, 11.02, 30.8, 2.6, 1.65)
            detail.box((x, 11.11, 31.62), (.12, .12, 1.7), "cream")
            _append(g, detail, lambda a, b, c, s=facing: (a, b * s, c))
    return g.build("HistoricCourt")


def _modern(Geometry):
    g = Geometry()
    # Exactly the previous three closed collision volumes. Front setbacks are
    # carved above the ground floors; they do not move the path/door anchors.
    for cx, cy, width, depth, height, floors in (
        (-20, 0, 22, 28, 53.8, 6), (20, -2, 22, 24, 45, 5),
    ):
        base = 1
        setback = base + (floors - 1) * 8.8
        g.box((cx, cy, setback / 2), (width - 1.7, depth - 2, setback), "cream")
        g.box((cx, cy, (height + setback) / 2),
              (width - 1.7, depth - 5, height - setback), "cream")
        for facing in (-1, 1):
            f = Geometry()
            for row in range(floors):
                z = 1 + row * 8.8
                front = depth / 2 - (1.5 if row == floors - 1 else 0)
                for col in range(3):
                    x0 = cx - 11 + col * (22 / 3)
                    x = x0 + 11 / 3
                    inner = (cx < 0 and col == 2) or (cx > 0 and col == 0)
                    if row == 0 and inner:
                        f.box((x, front - .4, z + 4.4), (22 / 3, .8, 8.8), "cream")
                        continue
                    _bay(f, x0, x0 + 22 / 3, front, z, 8.8,
                         "brick" if col == (0 if cx < 0 else 2) else "cream",
                         width=5.25, height=5.75, bottom=1.3,
                         mullion=col != 1, light=(col + row) % 4 == 1,
                         sill=False)
                    if row > 0 and col == (0 if cx < 0 else 2):
                        _balcony(f, x, front, z + .2, "modern", width=6.3, depth=2.1)
                        # Thin side screen/floor lines make a loggia stack.
                        f.box((x + (3.1 if cx < 0 else -3.1), front + 1,
                               z + 4.3), (.15, 2, 8.6), "metal")
                f.box((cx, front + .02, z), (22, .12, .18), "silver")
            door = -11.78 if cx < 0 else 11.78
            _closed_door(f, door, depth / 2 + .05, "dark")
            _canopy(f, door, depth / 2 + .05, "modern")
            _append(g, f, lambda x, y, z, s=facing, c=cy: (x, c + s * y, z))
        for side in (-1, 1):
            x = cx + side * width / 2
            if abs(x) < 20:
                continue
            detail = Geometry()
            for row in range(floors):
                for col in range(3):
                    a = -depth / 2 + col * depth / 3
                    _bay(detail, a, a + depth / 3, abs(x), 1 + row * 8.8,
                         8.8, "cream", width=4.5, height=5.8, bottom=1.3,
                         sill=False, mullion=False)
            _append(g, detail, lambda a, b, c, s=side, yy=cy: (s * b, a + yy, c))
        g.box((cx, cy, height + .15), (width + .25, depth - 2.5, .3), "roof")
        for y in (cy - depth / 2 + 1.3, cy + depth / 2 - 1.3):
            g.box((cx, y, height + .5), (width + .25, .18, .7), "metal")
        g.box((cx, cy, height + .8), (7, 5.5, 1.3), "cream")
        g.box((cx, cy, height + 1.55), (7.35, 5.85, .2), "metal")
    g.box((0, -1, 24.7), (18, 20.2, 49.4), "panelDark")
    for facing in (-1, 1):
        f = Geometry()
        for row in range(5):
            z = 1 + row * 8.8
            _pane(f, 0, 11.0, z, 15, 8.3, row % 3 == 1)
            for x in (-7.5, -3.75, 0, 3.75, 7.5):
                f.box((x, 11.14, z + 4.15), (.13, .22, 8.5), "metal")
            f.box((0, 11.16, z), (15.2, .25, .16), "metal")
            # Diagonal stair-like landing lines are deliberately behind glazing.
            f.box((0, 10.72, z + 3.8), (14.6, .3, .15), "panel")
        for x in (-8.6, 8.6):
            for dx in (-.24, .24):
                f.box((x + dx, 11.26, 24.8), (.12, .5, 49), "wood")
        _append(g, f, lambda x, y, z, s=facing: (x, -1 + s * y, z))
    g.box((0, -1, 49.6), (18.4, 22.4, .4), "roof")
    return g.build("ModernCourt")


def _private(Geometry):
    g = Geometry()
    for side in (-1, 1):
        cx, door = side * 17, side * 11.78
        g.box((cx, 0, .35), (24.6, 24.6, .7), "stone")
        g.box((cx, 0, 8.9), (22.3, 22.2, 17), "brick" if side < 0 else "plaster")
        for facing in (-1, 1):
            f = Geometry()
            f.box((cx, 11.6, 17.25), (24, .8, .3),
                  "brick" if side < 0 else "plaster")
            for row in range(2):
                for col in range(3):
                    a = cx - 12 + col * 8
                    x = a + 4
                    if row == 0 and abs(x - door) < 3:
                        f.box((x, 11.6, 5), (8, .8, 8.5),
                              "brick" if side < 0 else "plaster")
                        continue
                    _bay(f, a, a + 8, 12, .7 + row * 8.2, 8.2,
                         "brick" if side < 0 else "plaster",
                         width=4.15 if side < 0 else 4.7, height=4.6,
                         bottom=1.6, decorated=side < 0,
                         light=(row + col) % 4 == 1)
            _closed_door(f, door, 12.2, "wood")
            f.box((door, 13.75, .16), (6.9, 3.5, .32), "stone")
            # Individually pitched porch roof, visually meets the existing path.
            _hip(f, door, 13.7, 7, 3.7, 7.6, 1.0, ridge=1.7)
            for dx in (-3.15, 3.15):
                f.box((door + dx, 15, 3.95), (.16, .16, 7.35), "wood")
                f.box((door + dx, 15, .45), (.4, .4, .6), "stone")
            for z in (1, 8.6, 17.1):
                f.box((cx, 12.08, z), (24.4, .24, .2), "cream")
            for x in (cx - 11.55, cx + 11.55):
                f.box((x, 12.12, 9), (.35, .3, 16.4), "brickLight" if side < 0 else "wood")
            _append(g, f, lambda x, y, z, s=facing: (x, s * y, z))
        for end in (-1, 1):
            detail = Geometry()
            for row in range(2):
                for a, b in ((-12, 0), (0, 12)):
                    _bay(detail, a, b, 12, .7 + row * 8.2, 8.2,
                         "brick" if side < 0 else "plaster", width=4, height=4.6,
                         bottom=1.6, light=row == 1)
            _append(g, detail, lambda x, y, z, c=cx, s=end: (c + s * y, x, z))
        if side < 0:
            # Brick cottage: tall north/south gables and a ridge along depth.
            g.mesh([(cx - 12.8, -12.8, 17.4), (cx + 12.8, -12.8, 17.4),
                    (cx + 12.8, 12.8, 17.4), (cx - 12.8, 12.8, 17.4),
                    (cx, -12.8, 23.4), (cx, 12.8, 23.4)],
                   [(0, 1, 4), (3, 5, 2), (0, 4, 5, 3), (1, 2, 5, 4),
                    (3, 2, 1, 0)], "roof")
            for facing in (-1, 1):
                detail = Geometry()
                _prism(detail, [(cx - 11.8, 17.4), (cx + 11.8, 17.4),
                                (cx, 23)], 12.6, 12.85, "brickLight")
                _pane(detail, cx, 12.94, 18.4, 2.3, 2.35)
                detail.box((cx, 13.04, 19.6), (.13, .14, 2.4), "cream")
                _append(g, detail, lambda x, y, z, s=facing: (x, s * y, z))
        else:
            # Plaster cottage: low hipped roof plus independent timber dormers.
            _hip(g, cx, 0, 25.6, 25.6, 17.4, 5.1, ridge=3.8)
            for facing in (-1, 1):
                g.box((cx, facing * 7.2, 19.2), (5.2, 4.6, 3.2), "wood")
                _hip(g, cx, facing * 7.2, 5.9, 5.2, 20.85, 1.3, ridge=1.5)
                detail = Geometry()
                _pane(detail, cx, 9.55, 18.3, 3.9, 2.1)
                detail.box((cx, 9.7, 19.4), (.14, .16, 2.2), "cream")
                _append(g, detail, lambda x, y, z, s=facing: (x, s * y, z))
        g.box((cx + side * 6, -3.5, 21.4), (1.7, 1.9, 8), "brick")
        g.box((cx + side * 6, -3.5, 25.3), (2.05, 2.25, .2), "metal")
        for x in (cx - 11.65, cx + 11.65):
            _drain(g, x, -12.55, 17.4)
        for y in (-12.65, 12.65):
            g.tube((cx - 12.35, y, 17.45), (cx + 12.35, y, 17.45), .1, "metal", 6)
    # Original parcel/gate cuts are retained. Individual timber boards provide
    # rhythm without a solid apartment-like street wall.
    for facing in (-1, 1):
        for lo, hi in ((-31, -14.6), (-8.9, 8.9), (14.6, 31)):
            for z in (1, 2.7):
                g.box(((lo + hi) / 2, facing * 16, z), (hi - lo, .15, .16), "wood")
            count = math.ceil((hi - lo) / .85)
            for i in range(count):
                x = lo + (i + .5) * (hi - lo) / count
                g.box((x, facing * 16, 1.7), (.6, .13, 2.9), "wood")
            for x in (lo, hi):
                g.box((x, facing * 16, 1.8), (.3, .3, 3.6), "cream")
                g.box((x, facing * 16, 3.65), (.38, .3, .12), "roof")
    return g.build("PrivateDuplex")


def build(Geometry):
    """Return six replacement objects, compatible with the normal UV pipeline."""
    objects = [_panel(Geometry), _panel(Geometry, True), _brick(Geometry),
               _modern(Geometry), _historic(Geometry), _private(Geometry)]
    for obj in objects:
        obj.data.calc_loop_triangles()
        count = len(obj.data.loop_triangles)
        if count > 16000:
            raise ValueError(f"{obj.name}: {count} triangles exceeds housing budget")
        obj["Goal8OriginalArchitecture"] = True
    if sum(len(obj.data.loop_triangles) for obj in objects) > 75000:
        raise ValueError("Residential family library exceeds 75000 triangles")
    return objects
