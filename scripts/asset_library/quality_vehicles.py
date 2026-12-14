# -*- coding: utf-8 -*-
"""Original vehicle surfaces. Frozen physical chassis, mounts and dynamics are inputs.

Meshes are decoration only. No mechanical coefficients are derived from this file.
"""
import math
import bpy
from mathutils import Vector
from asset_library.quality_commercial import bevel
from asset_library.scooter import loft, fender


def pane(g, points, material, thickness=.025):
    n = (Vector(points[1]) - Vector(points[0])).cross(Vector(points[2]) - Vector(points[0])).normalized() * thickness / 2
    v = [tuple(Vector(p) + n * side) for side in (-1, 1) for p in points]
    count = len(points)
    g.mesh(v, [tuple(reversed(range(count))), tuple(range(count, count * 2))] +
           [(i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count)], material)


def sedan(Geometry):
    g = Geometry()
    sections = [(-7.1, 3.25, .67), (-6.6, 3.72, .84), (-5.5, 3.92, .92),
                (-3.7, 3.94, 1.05), (0, 3.94, 1.05), (3.6, 3.9, .97),
                (6.2, 3.62, .78), (7.0, 3.1, .55)]
    v = []
    for y, w, h in sections:
        v.extend([(-w * .87, y, -.64), (w * .87, y, -.64),
                  (w, y, -.3), (w, y, h * .52), (w * .94, y, h),
                  (w * .72, y, h + .07), (-w * .72, y, h + .07),
                  (-w * .94, y, h), (-w, y, h * .52), (-w, y, -.3)])
    n = 10
    faces = [tuple(reversed(range(n)))]
    for row in range(len(sections) - 1):
        for i in range(n):
            faces.append((row * n + i, row * n + (i + 1) % n,
                          (row + 1) * n + (i + 1) % n, (row + 1) * n + i))
    faces.append(tuple(range((len(sections) - 1) * n, len(sections) * n)))
    g.mesh(v, faces, 'teal', True)
    shell = g.build('SedanBodyWorkpiece')
    # Real geometry cutouts, centered on the frozen wheelbase and suspension hub.
    for y in (-4, 4):
        bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=1.64, depth=12,
                                          location=(0, y, -1.15), rotation=(0, math.pi / 2, 0))
        cutter = bpy.context.object
        cutter.data.materials.append(shell.data.materials['dark'])
        mod = shell.modifiers.new('Wheel arch clearance', 'BOOLEAN')
        mod.operation, mod.object = 'DIFFERENCE', cutter
        bpy.context.view_layer.objects.active = shell
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(cutter, do_unlink=True)
    g = Geometry()
    # Sedan has a separate boot, a gently crowned roof and four actual window panes.
    loft(g, [(-3.0, 3.59, .15, .03), (-2.65, 3.65, 2.7, .11),
             (.65, 3.69, 2.75, .12), (1.05, 3.63, .15, .03)], 'teal', 16)
    pane(g, [(-3.28, 3.25, 1.02), (3.28, 3.25, 1.02),
             (2.62, .88, 3.59), (-2.62, .88, 3.59)], 'glass')
    pane(g, [(-3.2, -4.55, 1.08), (-2.59, -2.75, 3.59),
             (2.59, -2.75, 3.59), (3.2, -4.55, 1.08)], 'glass')
    for side in (-1, 1):
        for lower_front, lower_back, upper_front, upper_back in ((3.06, -.42, .76, -.42), (-.66, -4.35, -.66, -2.63)):
            pane(g, [(side * 3.35, lower_front, 1.1), (side * 3.35, lower_back, 1.1),
                     (side * 2.73, upper_back, 3.54), (side * 2.73, upper_front, 3.54)], 'glass')
        for a, b in [((side * 3.36, 3.25, 1.03), (side * 2.73, .85, 3.63)),
                     ((side * 3.3, -4.55, 1.03), (side * 2.7, -2.75, 3.63)),
                     ((side * 3.4, -.55, 1.03), (side * 2.77, -.55, 3.63))]:
            g.tube(a, b, .085, 'teal' if a[1] != -.55 else 'dark', 8)
        g.tube((side * 3.38, 3.14, 1.03), (side * 3.38, -4.4, 1.03), .045, 'dark', 6)
        # Door perimeter creases and thin flush handles. No borrowed X-pattern.
        for y in (-3.25, -.5, 2.4):
            g.tube((side * 3.925, y, -.3), (side * 3.84, y, .93), .018, 'dark', 5)
        g.tube((side * 3.89, -3.2, -.35), (side * 3.89, 2.35, -.35), .025, 'dark', 6)
        for y in (-1.3, 1.6):
            g.box((side * 3.95, y, .65), (.07, .65, .11), 'silver')
        g.tube((side * 3.45, 2.1, 1.16), (side * 4.07, 2.3, 1.3), .065, 'dark', 7)
        g.box((side * 4.15, 2.35, 1.35), (.52, .85, .42), 'teal')
        g.box((side * 4.17, 1.91, 1.36), (.4, .025, .28), 'silver')
        # Original restrained lamp signatures: housing, reflector, lens and narrow LED.
        g.box((side * 2.48, 6.79, .49), (1.75, .17, .62), 'dark')
        g.box((side * 2.48, 6.9, .51), (1.5, .08, .43), 'white')
        g.box((side * 2.48, 6.96, .34), (1.5, .04, .07), 'lamp')
        g.box((side * 2.8, -6.85, .55), (1.75, .12, .59), 'red')
        g.box((side * 2.72, -6.94, .54), (1.3, .04, .08), 'cream')
    for y, w in ((6.7, 6.9), (-6.8, 7.3)):
        g.box((0, y, -.28), (w, .42, .38), 'dark')
        g.box((0, y, -.05), (w * .95, .46, .12), 'teal')
    for z in (.15, .36, .57):
        g.box((0, 7.02, z), (2.65, .09, .09), 'dark')
    g.box((0, 7.09, -.16), (2.1, .07, .48), 'cream')
    g.box((0, -7.13, .38), (2.0, .06, .48), 'cream')
    for side in (-1, 1):
        # Window surround stays separate from the roof so the glass has real depth.
        g.tube((side * 2.73, -2.75, 3.65), (side * 2.73, .85, 3.65), .045, 'silver', 7)
    # A small modeled cabin is visible through glass and accommodates the existing seat.
    g.box((0, 2.2, 1.0), (5.7, 1.4, .8), 'dark')
    for x in (-1.25, 1.25):
        g.box((x, -.5, .55), (1.9, 2.4, .55), 'rubber')
        g.box((x, -1.5, 1.35), (1.9, .4, 1.8), 'rubber')
        g.box((x, -1.5, 2.45), (.9, .35, .5), 'rubber')
    g.box((0, -3.0, .6), (5.6, 1.4, .6), 'rubber')
    # Original modeled steering rim; art only, without a physical constraint.
    for i in range(24):
        a, b = i * math.tau / 24, (i + 1) * math.tau / 24
        g.tube((-1.25 + math.cos(a) * .64, 1.6 + math.sin(a) * .12, 1.65 + math.sin(a) * .54),
               (-1.25 + math.cos(b) * .64, 1.6 + math.sin(b) * .12, 1.65 + math.sin(b) * .54), .055, 'rubber', 6)
    for x, z in ((-.6, 1.65), (-1.9, 1.65), (-1.25, 1.11)):
        g.tube((-1.25, 1.6, 1.65), (x, 1.6, z), .045, 'dark', 6)
    # Combine the already-cut body with separate closed details only after Boolean.
    mesh = shell.data
    first = len(g.faces)
    g.mesh([tuple(v.co) for v in mesh.vertices],
           [tuple(p.vertices) for p in mesh.polygons], 'teal')
    for i, poly in enumerate(mesh.polygons):
        g.materials[first + i] = mesh.materials[poly.material_index].name
        g.smooth[first + i] = poly.use_smooth
    bpy.data.objects.remove(shell, do_unlink=True)
    obj = g.build('VolnaBody')
    from asset_library.quality_street_vehicles import paint
    return paint(bevel(obj, .045, 2))


def wheel(Geometry, bike=False):
    g = Geometry()
    radius, width, segments = (.85, .45, 32) if bike else (1.5, .8, 32)
    # Closed cross section with rounded tire shoulders, rather than a cylinder end cap.
    profile = [(-width * .5, radius * .68), (-width * .48, radius * .87),
               (-width * .32, radius * .98), (-width * .15, radius),
               (width * .15, radius), (width * .32, radius * .98),
               (width * .48, radius * .87), (width * .5, radius * .68)]
    vertices = [(x, math.cos(i * math.tau / segments) * r, math.sin(i * math.tau / segments) * r)
                for x, r in profile for i in range(segments)]
    faces = []
    for row in range(len(profile) - 1):
        for i in range(segments):
            j = (i + 1) % segments
            faces.append((row * segments + i, row * segments + j, (row + 1) * segments + j, (row + 1) * segments + i))
    g.mesh(vertices, faces, 'rubber', True)
    for side in (-1, 1):
        x = side * width * .49
        # Annular rim has genuine holes between the spokes.
        ring_profile = [(x - .03, radius * .70), (x + .03, radius * .70),
                        (x + .03, radius * .59), (x - .03, radius * .59)]
        v = [(xx, math.cos(i * math.tau / segments) * r, math.sin(i * math.tau / segments) * r)
             for xx, r in ring_profile for i in range(segments)]
        f = []
        for row in range(4):
            for i in range(segments):
                f.append((row * segments + i, row * segments + (i + 1) % segments,
                          ((row + 1) % 4) * segments + (i + 1) % segments,
                          ((row + 1) % 4) * segments + i))
        g.mesh(v, f, 'silver', True)
        g.tube((x, 0, 0), (x + side * .06, 0, 0), radius * .21, 'silver', 16)
        for i in range(6):
            a = i * math.tau / 6
            g.tube((x, math.cos(a) * radius * .2, math.sin(a) * radius * .2),
                   (x, math.cos(a + .13) * radius * .64, math.sin(a + .13) * radius * .64),
                   radius * .055, 'silver', 5)
    return g.build('MopedWheel' if bike else 'CarWheel')


def scooter(Geometry):
    g = Geometry()
    # Broad, stepped rear fairing and low real floorboard: contemporary city scooter.
    loft(g, [(-2.65, .12, .2, .18), (-2.35, .2, .72, .43), (-1.65, .23, .84, .47),
             (-.4, .15, .78, .39), (.1, -.1, .56, .2)], 'white', 16)
    loft(g, [(-1.9, .84, .25, .07), (-1.6, .9, .7, .12), (-.3, .91, .72, .13),
             (.5, .83, .55, .11), (.68, .77, .2, .06)], 'rubber', 20)
    g.box((0, .55, -.8), (2.1, 2.5, .2), 'dark')
    for side in (-1, 1):
        g.tube((side * .9, -.7, -.7), (side * .9, 1.7, -.55), .075, 'silver', 8)
        for y in (-.35, -.05, .25, .55, .85, 1.15):
            g.box((side * .65, y, -.67), (.55, .11, .035), 'rubber')
        # Panel creases, rear swingarm, damper and tightly spaced coil spring.
        g.tube((side * .79, -2.2, .2), (side * .79, -.6, .2), .02, 'dark', 5)
        g.tube((side * .26, -2, -.95), (side * .45, -.6, -.45), .11, 'metal', 8)
        g.tube((side * .42, -2, -.8), (side * .58, -1.25, .55), .065, 'silver', 8)
        for i in range(10):
            a, b = i * math.tau * .6, (i + 1) * math.tau * .6
            g.tube((side * .48 + math.cos(a) * .1, -1.87 + i * .055, -.6 + i * .1),
                   (side * .48 + math.cos(b) * .1, -1.87 + (i + 1) * .055, -.6 + (i + 1) * .1), .025, 'metal', 5)
    # Leg shield has a distinct broad front and narrow rear, with angular light recess.
    loft(g, [(1.15, .1, .32, .67), (1.5, .4, .65, 1.03),
             (1.95, .55, .74, 1.14), (2.16, .55, .6, 1.0), (2.27, .6, .15, .65)], 'white', 16)
    for side in (-1, 1):
        for z in (.05, .24, .43):
            g.box((side * .35, 2.17, z), (.24, .08, .07), 'dark')
        g.tube((side * .3, 2, -.95), (side * .3, 1.47, 1.65), .09, 'silver', 10)
        g.tube((side * .3, 2, -.95), (side * .3, 1.82, -.15), .14, 'metal', 10)
    fender(g, 2, -.95, 'white')
    fender(g, -2, -.95, 'dark')
    # Handlebar display, brake reservoirs and original twin mirrors.
    g.tube((0, 1.48, 1.4), (0, 1.1, 2.08), .13, 'dark', 10)
    g.tube((-1.2, 1.1, 2.1), (1.2, 1.1, 2.1), .085, 'silver', 10)
    g.box((0, 1.25, 2.13), (.8, .55, .17), 'dark')
    g.box((0, 1.2, 2.24), (.54, .35, .025), 'glassLight')
    for side in (-1, 1):
        g.tube((side * .83, 1.1, 2.1), (side * 1.28, 1.1, 2.1), .115, 'rubber', 12)
        g.tube((side * .8, 1.22, 2.07), (side * 1.24, 1.35, 2.0), .03, 'silver', 6)
        g.tube((side * .72, 1.2, 2.15), (side * 1.03, 1.35, 2.8), .035, 'silver', 7)
        g.box((side * 1.03, 1.35, 2.83), (.6, .13, .37), 'dark')
        g.box((side * 1.03, 1.27, 2.83), (.5, .025, .27), 'silver')
        g.box((side * .62, 2.05, 1.35), (.12, .12, .24), 'yellow')
    g.box((0, 2.16, 1.34), (.9, .12, .38), 'dark')
    g.box((0, 2.24, 1.34), (.76, .06, .21), 'white')
    g.box((0, 2.28, 1.25), (.7, .025, .035), 'lamp')
    # Rack and hard shell box with lid seam, hinge, latch and reflective strips.
    for side in (-1, 1):
        g.tube((side * .43, -1.65, .8), (side * .6, -2.9, 1.26), .065, 'metal', 8)
    for y in (-2, -2.45, -2.9):
        g.tube((-.65, y, 1.3), (.65, y, 1.3), .055, 'silver', 8)
    g.box((0, -2.65, 1.9), (1.8, 1.8, 1.15), 'terracotta')
    g.box((0, -2.65, 2.52), (1.88, 1.88, .16), 'dark')
    for side in (-1, 1):
        g.box((side * .91, -2.65, 1.98), (.025, 1.4, .28), 'cream')
    g.box((0, -3.57, 2.08), (.3, .06, .23), 'silver')
    g.box((0, -2.57, .6), (.88, .1, .18), 'red')
    g.box((0, -2.61, .13), (.65, .08, .34), 'cream')
    return bevel(g.build('DeliveryMopedBody'), .035, 2)


def build(Geometry):
    return [sedan(Geometry), wheel(Geometry), scooter(Geometry), wheel(Geometry, True)]

