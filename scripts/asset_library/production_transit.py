# -*- coding: utf-8 -*-
"""Three original service shells, authored for the fixed ServiceVehicle chassis.

Blender +Y front/+Z up -> Roblox (x,z,-y). Origin is the chassis origin, not the
geometric centre. Wheels, seats, collision and trolley poles belong to Factory;
this module supplies only massless visual geometry with an actual empty cabin.
"""

import math

NAMES = ("ServiceRefuseBody", "ServiceTramBody", "ServiceTrolleyBody")


def _append(g, detail, transform):
    start = len(g.faces)
    g.mesh([transform(*v) for v in detail.vertices], detail.faces, "metal")
    g.materials[start:] = detail.materials
    g.smooth[start:] = detail.smooth


def _extrude(g, polygon, lo, hi, axis, material):
    n = len(polygon)
    def vertex(a, b, d):
        return (d, a, b) if axis == 0 else (a, d, b) if axis == 1 else (a, b, d)
    verts = [vertex(a, b, d) for d in (lo, hi) for a, b in polygon]
    faces = [tuple(reversed(range(n))), tuple(range(n, n * 2))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    g.mesh(verts, faces, material)


def _glass(g, points, vector=(0, -.055, 0)):
    n = len(points)
    verts = points + [tuple(a + b for a, b in zip(p, vector)) for p in points]
    faces = [tuple(range(n)), tuple(reversed(range(n, n * 2)))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    g.mesh(verts, faces, "glass")


def _outline(width, depth, chamfer=.2):
    a, b = width / 2, depth / 2
    c = min(chamfer, a * .3, b * .3)
    return [(-a + c, -b), (a - c, -b), (a, -b + c), (a, b - c),
            (a - c, b), (-a + c, b), (-a, b - c), (-a, -b + c)]


def _soft_box(g, pos, size, material, radius=.13):
    x, y, z = pos
    width, depth, height = size
    r = min(radius, min(size) * .3)
    rings = []
    for dz, inset in ((-height / 2, r), (-height / 2 + r, 0),
                      (height / 2 - r, 0), (height / 2, r)):
        rings.extend([(x + u, y + v, z + dz)
                      for u, v in _outline(width - inset, depth - inset, max(.04, r))])
    faces = [tuple(reversed(range(8))), tuple(range(24, 32))]
    for ring in range(3):
        for i in range(8):
            a, b = ring * 8 + i, ring * 8 + (i + 1) % 8
            faces.append((a, b, b + 8, a + 8))
    first = len(g.faces)
    g.mesh(rings, faces, material, True)
    g.smooth[first] = g.smooth[first + 1] = False


def _seat(g, x, y, cushion=1.8, driver=False):
    material = "navy" if not driver else "rubber"
    _soft_box(g, (x, y, cushion), (1.7, 1.6, .28), material)
    _soft_box(g, (x, y - .7, cushion + .93), (1.72, .3, 1.8), material)
    _soft_box(g, (x, y - .68, cushion + 1.95), (1.15, .32, .42), material)
    for dx in (-.55, .55):
        g.tube((x + dx, y - .5, .38), (x + dx, y - .5, cushion - .15),
               .075, "metal", 6)
    if driver:
        for dx in (-.83, .83):
            g.box((x + dx, y - .05, cushion + .55), (.12, .9, .12), "rubber")


def _wheel(g, x, y, z):
    # Steering wheel, not a road wheel. The plane tilts toward the driver.
    for i in range(20):
        a, b = i * math.tau / 20, (i + 1) * math.tau / 20
        def p(t):
            return (x + .58 * math.cos(t), y + .26 * math.sin(t),
                    z + .47 * math.sin(t))
        g.tube(p(a), p(b), .055, "rubber", 6)
    for angle in (math.pi / 2, math.pi * 7 / 6, math.pi * 11 / 6):
        g.tube((x, y, z), (x + .5 * math.cos(angle),
                           y + .22 * math.sin(angle), z + .41 * math.sin(angle)),
               .045, "metal", 6)
    g.tube((x, y, z), (x, y + .55, z - .45), .09, "metal", 8)
    _soft_box(g, (x, y, z), (.4, .22, .25), "rubber", .06)


def _dashboard(g, width, y, driver_x, z=2.5):
    _soft_box(g, (0, y, z), (width, .95, .85), "dark", .18)
    _soft_box(g, (driver_x, y - .46, z + .23), (2.1, .2, .68), "rubber", .08)
    # Instrument cluster, original simple geometry, no brand/bitmap labels.
    for dx in (-.48, .48):
        g.tube((driver_x + dx, y - .58, z + .27),
               (driver_x + dx, y - .65, z + .27), .23, "clockFace", 14)
        g.tube((driver_x + dx, y - .7, z + .27),
               (driver_x + dx + .12, y - .7, z + .35), .015, "dark", 4)
    for x in (-width / 2 + .6, width / 2 - .6):
        for dx in (-.15, 0, .15):
            g.box((x + dx, y - .5, z + .15), (.04, .035, .35), "silver")
    g.box((.6, y - .53, z + .13), (1.2, .04, .45), "glassLight")
    for dx in (-.4, 0, .4):
        g.box((.6 + dx, y - .57, z - .24), (.13, .08, .12), "metal")
    _wheel(g, driver_x, y - 1, z + .25)


def _arch_panel(g, y0, y1, x, z0, z1, centers, material, radius=1.85):
    """Side plate with true concave lower wheel cutouts, no Boolean shading."""
    points = [(y0, z0)]
    for center in sorted(centers):
        half = math.sqrt(max(0, radius * radius - (z0 + 1.15) ** 2))
        lo, hi = center - half, center + half
        if hi < y0 or lo > y1:
            continue
        angle = math.asin((z0 + 1.15) / radius)
        points.append((max(y0, lo), z0))
        for i in range(17):
            t = math.pi - angle - i * (math.pi - 2 * angle) / 16
            y = center + radius * math.cos(t)
            if y0 <= y <= y1:
                points.append((y, -1.15 + radius * math.sin(t)))
        points.append((min(y1, hi), z0))
    points += [(y1, z0), (y1, z1), (y0, z1)]
    _extrude(g, points, x - .08, x + .08, 0, material)


def _nose(g, half, front, z0, z1, material, chamfer=.7, depth=1.7):
    polygon = [(-half, front - depth), (-half, front - chamfer),
               (-half + chamfer, front), (half - chamfer, front),
               (half, front - chamfer), (half, front - depth)]
    _extrude(g, polygon, z0, z1, 2, material)


def _windscreen(g, half, front, bottom, top, retreat=.6):
    # Three flat designed facets; no warped windshield quads or weighted normals.
    w = half - .65
    lower, upper = front - .1, front - .1 - retreat
    _glass(g, [(-w, lower, bottom), (w, lower, bottom),
               (w, upper, top), (-w, upper, top)])
    for side in (-1, 1):
        _glass(g, [(side * w, lower, bottom), (side * (half - .08), lower - .65, bottom),
                   (side * (half - .08), upper - .65, top), (side * w, upper, top)],
               vector=(-side * .04, -.03, 0))
        g.tube((side * w, lower + .02, bottom - .05),
               (side * w, upper + .02, top + .05), .065, "rubber", 6)
    g.box((0, lower, bottom - .045), (w * 2, .16, .12), "rubber")
    g.box((0, upper, top + .045), (w * 2, .16, .12), "rubber")
    for x in (-w * .5, w * .5):
        g.tube((x, lower + .07, bottom + .14),
               (x + .5, lower - retreat * .4 + .07, bottom + (top - bottom) * .4),
               .027, "metal", 5)


def _front_lamps(g, half, y, z, bus=False):
    for side in (-1, 1):
        x = side * (half - 1.1)
        _soft_box(g, (x, y - .02, z), (1.25, .16, .46), "dark", .065)
        _soft_box(g, (x - side * .19, y + .075, z), (.68, .055, .25), "lamp", .035)
        _soft_box(g, (x + side * .43, y + .08, z), (.22, .05, .24), "yellow", .03)
        if bus:
            g.box((x, y + .09, z - .4), (.8, .045, .07), "lamp")
    g.box((0, y + .08, z - .22), (1.8, .055, .42), "cream")
    g.box((0, y + .12, z - .22), (1.4, .015, .07), "dark")


def _refuse(Geometry):
    g = Geometry()
    # Front cab is genuinely hollow. Central floor avoids the wheel volumes.
    g.box((0, 6.9, .6), (7.2, 6.8, .22), "metal")
    _nose(g, 4.68, 10.8, -.5, 2.4, "yellow", chamfer=.6)
    _nose(g, 4.8, 10.92, -.6, -.28, "dark", chamfer=.65)
    _windscreen(g, 4.6, 10.62, 2.45, 5.25, retreat=.75)
    for side in (-1, 1):
        _arch_panel(g, 3.65, 9.1, side * 4.6, -.5, 2.4, (5.5,), "yellow")
        _glass(g, [(side * 4.57, 4.25, 2.55), (side * 4.57, 9.8, 2.55),
                   (side * 4.57, 9.12, 5.25), (side * 4.57, 4.25, 5.25)],
               vector=(-side * .055, 0, 0))
        g.box((side * 4.56, 4.03, 3.85), (.18, .34, 3.1), "yellow")
        g.box((side * 4.56, 6.0, 3.88), (.12, .13, 2.8), "rubber")
        g.box((side * 4.56, 6.95, 2.48), (.18, 6.4, .18), "yellow")
        _extrude(g, [(9.7, 2.4), (9.86, 2.4), (9.11, 5.3), (8.95, 5.3)],
                 side * 4.56 - .07, side * 4.56 + .07, 0, "yellow")
        g.box((side * 4.69, 4.7, 2.2), (.07, .62, .11), "dark")
        g.box((side * 4.5, 5.2, 5.5), (.32, 3.4, .28), "yellow")
        # Mirror remains inside the agreed ten-stud total envelope.
        g.tube((side * 4.6, 9.05, 4.65), (side * 4.81, 8.85, 4.65), .055, "metal", 6)
        _soft_box(g, (side * 4.82, 8.78, 4.25), (.32, .55, 1.0), "rubber", .08)
        g.box((side * 4.3, 4.5, .1), (.85, 1.4, .12), "metal")
        for dy in (-.35, 0, .35):
            g.box((side * 4.3, 4.5 + dy, .18), (.73, .07, .03), "silver")
    # Roof has rolled shoulders and a shallow brow, not a floating large cube.
    _extrude(g, [(x, y + 6.95) for x, y in _outline(9.4, 6.2, .55)],
             5.3, 5.66, 2, "yellow")
    g.box((0, 3.92, 3.1), (8.9, .18, 4.4), "yellow")
    _glass(g, [(-2.6, 3.8, 3.2), (2.6, 3.8, 3.2),
               (2.6, 3.8, 4.85), (-2.6, 3.8, 4.85)])
    _dashboard(g, 7.8, 9.3, -2.35, 2.45)
    _seat(g, -2.35, 6.8, 1.45, True)
    _seat(g, 2.35, 6.8, 1.45)
    for x in (-2.8, 2.8):
        g.box((x, 7.3, 5.77), (.7, .55, .21), "metal")
        _soft_box(g, (x, 7.3, 6.0), (.54, .46, .28), "yellow", .09)
    _front_lamps(g, 4.45, 10.81, .4)
    g.box((0, 10.84, 1.45), (4.5, .06, .58), "dark")
    for z in (1.3, 1.48, 1.66):
        g.box((0, 10.88, z), (4.3, .04, .045), "metal")

    # Collection body: bowed upper shoulders, ribbed pressed sides and a real
    # recessed rear loading pocket. It is a static original visual mechanism.
    cross = [(-4.7, .75), (4.7, .75), (4.85, 1.35), (4.85, 5.2),
             (4.45, 6.0), (3.75, 6.3), (-3.75, 6.3), (-4.45, 6.0),
             (-4.85, 5.2), (-4.85, 1.35)]
    _extrude(g, cross, -8.7, 3.0, 1, "olive")
    for side in (-1, 1):
        for y in (-7.8, -4.4, -.9, 2.6):
            _soft_box(g, (side * 4.89, y, 3.45), (.16, .2, 4.65), "olive", .04)
        g.box((side * 4.88, -2.8, 1.1), (.09, 10.9, .18), "yellow")
        g.box((side * 4.9, -.9, 3.5), (.07, 4.2, 1.15), "cream")
        for y in (-2.1, -1.4, -.7, 0):
            g.box((side * 4.95, y, 3.5), (.03, .35, .13), "olive")
        _arch_panel(g, -8.6, 2.9, side * 4.55, -.55, .8, (-5.5,), "dark", 1.85)
        g.tube((side * 4.86, -7.9, 1.1), (side * 4.86, -9.8, 4.5), .12, "metal", 8)
        g.tube((side * 4.86, -6.8, .95), (side * 4.86, -8.7, 4.0), .08, "silver", 8)
        g.box((side * 4.5, -9.3, 3.2), (.32, 1.6, 5.4), "olive")
        g.box((side * 4.72, -10.25, 2.5), (.2, .23, 2.8), "metal")
        for z in (1.2, 3.9, 5.7):
            g.tube((side * 4.54, -9.55, z), (side * 4.54, -10.0, z), .11, "silver", 8)
    # Hopper walls surround an empty pocket rather than cover its mouth.
    g.box((0, -8.95, 3.1), (8.4, .18, 4.8), "dark")
    g.box((0, -9.8, .65), (8.7, 2.2, .3), "metal")
    g.box((0, -9.45, 5.7), (8.7, 1.6, .55), "olive")
    for side in (-1, 1):
        _extrude(g, [(-10.8, .7), (-8.8, .7), (-8.8, 5.5), (-9.6, 5.5),
                     (-10.8, 2.15)], side * 4.2 - .12, side * 4.2 + .12, 0, "olive")
        g.box((side * 3.75, -10.78, 1.6), (.52, .16, 1.3), "dark")
        for z, material in ((1.3, "red"), (1.65, "yellow"), (1.95, "lamp")):
            g.box((side * 3.75, -10.89, z), (.4, .07, .22), material)
    for x in (-2.2, 2.2):
        g.box((x, -10.8, .2), (1.15, .4, .22), "metal")
        g.tube((x, -10.6, .3), (x, -9.95, 2.4), .085, "silver", 8)
        g.tube((x, -10.6, .3), (x, -9.45, 1.65), .13, "metal", 8)
    g.box((0, -10.45, .05), (4.2, .5, .22), "yellow")
    for x in (-1.5, -.5, .5, 1.5):
        g.box((x, -10.73, .05), (.45, .045, .22), "red")
    return g.build("ServiceRefuseBody")


def _intervals(lo, hi, cuts):
    cursor = lo
    for a, b in sorted(cuts):
        if a > cursor:
            yield cursor, a
        cursor = max(cursor, b)
    if cursor < hi:
        yield cursor, hi


def _saloon_side(g, half, length, roof, doors, wheels, accent):
    for side in (-1, 1):
        cuts = [(center - 1.55, center + 1.55) for center in doors] if side > 0 else []
        for lo, hi in _intervals(-length + 1.5, length - 1.5, cuts):
            _arch_panel(g, lo, hi, side * (half - .08), -.45, 2.35,
                        wheels, accent, 1.75 if length > 16 else 1.85)
            # A complete upper window band, divided by narrow structural posts.
            count = max(1, math.ceil((hi - lo) / 3.7))
            for i in range(count):
                a = lo + i * (hi - lo) / count
                b = lo + (i + 1) * (hi - lo) / count
                if b - a < .35:
                    continue
                last = abs(hi - (length - 1.5)) < .01 and i == count - 1
                lower_front = length - .77 if last else b - .13
                upper_front = lower_front - (1.45 if length > 16 else .35) if last else b - .13
                _glass(g, [(side * (half - .13), a + .13, 2.58),
                           (side * (half - .13), lower_front, 2.58),
                           (side * (half - .13), upper_front, roof - .5),
                           (side * (half - .13), a + .13, roof - .5)],
                       vector=(-side * .055, 0, 0))
                if last:
                    _extrude(g, [(lower_front - .08, 2.48), (lower_front + .08, 2.48),
                                 (upper_front + .08, roof - .5),
                                 (upper_front - .08, roof - .5)],
                             side * (half - .19) - .08,
                             side * (half - .19) + .08, 0, "cream")
                g.box((side * (half - .1), a, (roof + 2.05) / 2),
                      (.16, .16, roof - 2.05), "dark")
                g.box((side * (half - .085), (a + b) / 2, 2.43),
                      (.13, b - a, .15), "cream")
                header_end = upper_front + .08 if last else b
                g.box((side * (half - .09), (a + header_end) / 2, roof - .25),
                      (.15, header_end - a, .5), "cream")
            g.box((side * (half - .03), (lo + hi) / 2, 1.95),
                  (.055, hi - lo, .16), "cream")
        for center in doors if side > 0 else ():
            # Two leaves are parked parallel to the body beyond the clear
            # aperture. No panel or opaque chassis shell spans the door volume.
            for direction in (-1, 1):
                y = center + direction * 2.06
                _glass(g, [(half - .22, y - .45, .38),
                           (half - .22, y + .45, .38),
                           (half - .22, y + .45, roof - .35),
                           (half - .22, y - .45, roof - .35)],
                       vector=(-.045, 0, 0))
                g.box((half - .13, y, .55), (.13, .9, .2), "dark")
                g.box((half - .13, center + direction * 1.57, roof / 2),
                      (.15, .13, roof - .15), "dark")
                g.box((half - .4, center + direction * 1.37, 2.3),
                      (.08, .12, 1.4), "yellow")
            g.box((half - .14, center, roof - .12), (.21, 3.25, .2), "cream")
            g.box((half - .46, center, .7), (.85, 3.1, .15), "metal")
            g.box((half - .35, center, .765), (.55, 2.9, .02), "yellow")
        # Marker lenses are contained in the side trim; no floating lamp cubes.
        for y in (-length + 2.1, 0, length - 2.1):
            g.box((side * (half - .035), y, 1.05), (.045, .3, .12), "yellow")


def _bus_end(g, half, length, roof, accent, front=True):
    sign = 1 if front else -1
    detail = type(g)()
    _nose(detail, half - .12, length - .15, -.5, 2.35, accent, .7, 1.65)
    if front:
        _windscreen(detail, half - .16, length - .02, 2.5, roof - .55,
                    retreat=1.45 if length > 16 else .35)
        _front_lamps(detail, half - .6, length - .14, 1.15, True)
        brow = length - (1.56 if length > 16 else .38)
        _nose(detail, half - .12, brow, roof - .55, roof - .02,
              "cream", .6, .9)
        # The physical route display is empty; runtime owns readable route text.
        detail.box((0, brow + .06, roof - .29), (5.3, .12, .4), "dark")
        if length > 16:
            for side in (-1, 1):
                detail.tube((side * (half - .48), length - .46, .8),
                            (side * (half - .48), length - .46, 2.15),
                            .035, "lamp", 6)
    else:
        _glass(detail, [(-half + .65, length - .12, 2.65),
                        (half - .65, length - .12, 2.65),
                        (half - .65, length - .12, roof - .58),
                        (-half + .65, length - .12, roof - .58)])
        for x in (-half + .43, half - .43):
            detail.box((x, length - .18, (roof + 2.1) / 2),
                       (.25, .2, roof - 2.0), "cream")
        for x in (-half + 1.3, half - 1.3):
            _soft_box(detail, (x, length - .14, 1.25), (.55, .12, 1.2), "dark", .07)
            for dz, material in ((-.3, "red"), (0, "yellow"), (.3, "red")):
                detail.box((x, length - .07, 1.25 + dz), (.39, .045, .2), material)
        detail.box((0, length - .12, .95), (1.8, .05, .4), "cream")
        for x in (-2, 2):
            detail.box((x, length - .13, 1.8), (1.1, .04, .07), "metal")
        detail.box((0, length - .2, roof - .3), (half * 2 - .7, .25, .55), "cream")
    header_y = brow - .05 if front else length - .45
    detail.box((0, header_y, roof - .08), (half * 2 - 1, .8, .16), "cream")
    _append(g, detail, lambda x, y, z: (x, sign * y, z))


def _public_interior(g, half, length, roof, driver, seat_x, rows, cushion, doors):
    driver_x, driver_y, driver_z = driver
    # SeatPart anchors from Factory are distinct from these visible cushions.
    for x in (-seat_x, seat_x):
        for y in rows:
            _seat(g, x, y, cushion)
    _seat(g, driver_x, driver_y, driver_z - .1, True)
    _dashboard(g, half * 2 - 1.2, length - 2.0, driver_x, 2.6)
    partition = driver_y - 2.3
    for side in (-1, 1):
        # The trolley front door is beside the cab. Its positive-X partition
        # must not project across the standing/boarding volume of that doorway.
        if side > 0 and any(abs(partition - door) < 1.75 for door in doors):
            continue
        a, b = (1.15, half - .38) if side > 0 else (-half + .38, -1.15)
        _glass(g, [(a, partition, .4), (b, partition, .4),
                   (b, partition, roof - .3), (a, partition, roof - .3)])
        g.tube((side * 1.17, partition, .35),
               (side * 1.17, partition, roof - .2), .055, "metal", 6)
    for y in (-length + 4.0, -1.5, length - 5.0):
        for x in (-3.35, 3.35):
            g.tube((x, y, .3), (x, y, roof - .33), .055, "yellow", 6)
            g.tube((x, y, roof - 1), (x * .7, y, roof - 1), .05, "yellow", 6)
    for x in (-2.7, 2.7):
        g.tube((x, -length + 2.2, roof - .65),
               (x, length - 4.5, roof - .65), .055, "yellow", 6)
        for y in (-7, -1, 5):
            # Triangular hand loops, well outside the central ±1.2 aisle.
            g.tube((x, y, roof - .65), (x, y, roof - 1.15), .035, "rubber", 5)
            g.tube((x, y - .22, roof - 1.45), (x, y + .22, roof - 1.45), .035, "rubber", 5)
            for dy in (-.22, .22):
                g.tube((x, y, roof - 1.15), (x, y + dy, roof - 1.45), .035, "rubber", 5)
    for y in (-length + 4, 0, length - 5):
        for x in (-1.9, 1.9):
            g.box((x, y, roof - .055), (.45, 3.5, .05), "lamp")
    for center in doors:
        for offset in (-1.35, 1.35):
            g.tube((half - .65, center + offset, .35),
                   (half - .65, center + offset, roof - .3), .055, "yellow", 6)
    # A reserved standing zone, inset lower wall panels and small heater grilles.
    for side in (-1, 1):
        for y in (-length + 4, -2, length - 6):
            if side > 0 and any(abs(y - door) < 2.7 for door in doors):
                continue
            g.box((side * (half - .28), y, 1.0), (.16, 2.2, .75), "cream")
            for dz in (-.22, 0, .22):
                g.box((side * (half - .38), y, 1.0 + dz), (.04, 1.8, .04), "metal")


def _public(Geometry, tram):
    g = Geometry()
    half, length, roof = (4.8, 17.5, 6.85) if tram else (4.75, 15.5, 6.85)
    accent = "navy" if tram else "teal"
    doors = (8, -7) if tram else (9.5, -3.5)
    wheels = (-11, 11) if tram else (-10, 10)
    # Factory PassengerFloor top is exactly .775. The matching slab clears the
    # road/rail wheels and leaves 6.045 studs to the inside of the roof.
    g.box((0, 0, .7), (half * 2 - .3, length * 2 - 2.4, .15), "floorTile")
    _saloon_side(g, half, length, roof, doors, wheels, accent)
    for front in (True, False):
        _bus_end(g, half, length, roof, accent, front)
    # Chamfered closed roof with deliberately planar shoulders.
    roof_outline = [(x, y - (.55 if tram else 0))
                    for x, y in _outline(half * 2 - .18,
                                         length * 2 - (1.3 if tram else .2), .75)]
    _extrude(g, roof_outline, roof - .03, roof + .03, 2, "cream")
    for side in (-1, 1):
        g.box((side * (half - .18), -.55 if tram else 0, roof - .15),
              (.16, length * 2 - (2.8 if tram else 2.4), .22), "dark")
    if tram:
        for y in (-6, 5.8):
            _soft_box(g, (0, y, 6.95), (4.8, 3.4, .1), "metal", .03)
            for x in (-1.4, -.7, 0, .7, 1.4):
                g.box((x, y, 6.99), (.1, 2.5, .015), "dark")
        # Roof power shoe base only. Runtime/catenary contact is separate.
        g.box((0, -.5, 6.97), (2.6, 1.4, .06), "metal")
        for y in (-11, 11):
            g.box((0, y, -.25), (6.9, 4.2, .65), "dark")
            for x in (-3.4, 3.4):
                g.box((x, y, -.15), (.25, 4.8, .65), "metal")
        driver = (-2.5, 13.6, 2)
        rows, seat_x, cushion = (7, 3, -1, -5, -9), 2.2, 1.8
    else:
        for y in (-6.5, 4.7):
            _soft_box(g, (0, y, 6.95), (4.5, 3.1, .1), "metal", .03)
        # Separate Factory rods attach here: Roblox X±1,Y6.9,Z+3.
        for x in (-1, 1):
            g.box((x, -3, 6.93), (.5, .6, .12), "dark")
            g.tube((x, -3.15, 6.91), (x, -2.85, 6.91), .09, "silver", 8)
        # Rear electrical cabinet grille with actual narrow slat geometry.
        for side in (-1, 1):
            g.box((side * (half - .055), -12.9, 1.3), (.055, 2, 1.45), "dark")
            for z in (.8, 1.05, 1.3, 1.55, 1.8):
                g.box((side * (half - .03), -12.9, z), (.04, 1.8, .05), "metal")
        driver = (-2.4, 11.5, 1.55)
        rows, seat_x, cushion = (6, 2, -2, -6, -10), 2.15, 1.7
    _public_interior(g, half, length, roof, driver, seat_x, rows, cushion, doors)
    return g.build("ServiceTramBody" if tram else "ServiceTrolleyBody")


def build(Geometry):
    objects = [_refuse(Geometry), _public(Geometry, True), _public(Geometry, False)]
    for obj in objects:
        obj.data.calc_loop_triangles()
        if len(obj.data.loop_triangles) > 16000:
            raise ValueError(f"{obj.name} exceeds 16000 triangles")
        obj["Goal8OriginalServiceShell"] = True
    return objects
