"""Original delivery scooter and street vehicle shells; cosmetic geometry only.

Blender +Y forward, +Z up -> Roblox (x,z,-y), one unit = one stud.
Keep Moped.create/new, pose targets, chassis, wheels and dynamics unchanged.
ParkedBusBody also serves the actual service bus: its cabin must remain open.
The root generator owns canonical UV/export. This module performs no file IO.
"""

import math

import bpy

from asset_library.quality_vehicles import pane
from asset_library.production_vehicles import paint
from asset_library.production_transit import (
    _append,
    _extrude,
    _glass,
    _nose,
    _outline,
    _saloon_side,
    _soft_box,
)


def _loft(g, sections, material, segments=16):
    """Closed elliptical transverse sections with intentional smooth flanks."""
    vertices = [
        (
            math.cos(i * math.tau / segments) * width,
            y,
            z + math.sin(i * math.tau / segments) * height,
        )
        for y, z, width, height in sections
        for i in range(segments)
    ]
    faces = [tuple(reversed(range(segments)))]
    for row in range(len(sections) - 1):
        for i in range(segments):
            a, b = row * segments + i, row * segments + (i + 1) % segments
            faces.append((a, b, b + segments, a + segments))
    faces.append(tuple(range((len(sections) - 1) * segments, len(sections) * segments)))
    g.mesh(vertices, faces, material, True)


def _line(g, points, radius=0.022, material="dark", sides=5):
    for a, b in zip(points, points[1:]):
        g.tube(a, b, radius, material, sides)


def _fender(g, y, z, material):
    # Clearance includes the unchanged +/-0.35rad front steering, not only a
    # centered tyre. A shallow tapered wing avoids a narrow fixed side wall.
    n = 18
    vertices = []
    for width, radius in ((0.55, 0.98), (0.57, 1.06)):
        for side in (-1, 1):
            for i in range(n + 1):
                angle = 0.20 + (math.pi - 0.40) * i / n
                vertices.append(
                    (side * width, y + math.cos(angle) * radius, z + math.sin(angle) * radius)
                )
    stride = n + 1
    faces = []
    for i in range(n):
        faces.extend(
            (
                (i, i + 1, stride + i + 1, stride + i),
                (2 * stride + i, 3 * stride + i, 3 * stride + i + 1, 2 * stride + i + 1),
                (i, 2 * stride + i, 2 * stride + i + 1, i + 1),
                (stride + i, stride + i + 1, 3 * stride + i + 1, 3 * stride + i),
            )
        )
    faces.extend(
        ((0, stride, 3 * stride, 2 * stride), (n, 2 * stride + n, 3 * stride + n, stride + n))
    )
    g.mesh(vertices, faces, material, True)


def _append_cut_skin(g, skin):
    shell = skin.build("MopedSkinWorkpiece")
    for y in (-2, 2):
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=32,
            radius=0.98,
            depth=3.2,
            location=(0, y, -0.95),
            rotation=(0, math.pi / 2, 0),
        )
        cutter = bpy.context.object
        mod = shell.modifiers.new("Cosmetic tyre wheelwell", "BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.object = cutter
        bpy.context.view_layer.objects.active = shell
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(cutter, do_unlink=True)
    mesh = shell.data
    start = len(g.faces)
    g.mesh(
        [tuple(v.co) for v in mesh.vertices], [tuple(p.vertices) for p in mesh.polygons], "white"
    )
    for i, p in enumerate(mesh.polygons):
        g.materials[start + i] = mesh.materials[p.material_index].name
        g.smooth[start + i] = p.use_smooth
    bpy.data.objects.remove(shell, do_unlink=True)


def _moped(Geometry):
    g = Geometry()
    skin = Geometry()
    # Sculpted separate rear wings, saddle and a real open step-through recess.
    _loft(
        skin,
        [
            (-2.60, 0.23, 0.42, 0.25),
            (-2.38, 0.23, 0.61, 0.38),
            (-1.8, 0.30, 0.80, 0.52),
            (-0.8, 0.26, 0.78, 0.50),
            (-0.05, 0.12, 0.55, 0.30),
            (0.34, -0.04, 0.25, 0.16),
        ],
        "white",
        20,
    )
    _loft(
        g,
        [
            (-1.82, 0.82, 0.28, 0.08),
            (-1.60, 0.86, 0.68, 0.14),
            (-0.6, 0.86, 0.71, 0.16),
            (0.35, 0.81, 0.55, 0.14),
            (0.60, 0.76, 0.20, 0.07),
        ],
        "rubber",
        20,
    )
    for side in (-1, 1):
        _line(
            g,
            [
                (side * 0.59, -2.10, 0.53),
                (side * 0.66, -1.5, 0.60),
                (side * 0.66, -0.75, 0.54),
                (side * 0.47, -0.15, 0.32),
            ],
            0.018,
            "metal",
            5,
        )
        # Peg top exactly z=-.55 at Blender(+/- .85,+1.05,-.55).
        _soft_box(g, (side * 0.85, 1.05, -0.61), (0.43, 0.64, 0.12), "rubber", 0.04)
        for y in (0.85, 1.05, 1.25):
            g.box((side * 0.85, y, -0.542), (0.32, 0.055, 0.015), "silver")
        g.tube((side * 0.76, -0.6, -0.70), (side * 0.76, 1.45, -0.59), 0.065, "metal", 8)
        g.tube((side * 0.34, -2, -0.95), (side * 0.51, -0.7, -0.3), 0.11, "metal", 8)
        g.tube((side * 0.43, -2, -0.75), (side * 0.60, -1.35, 0.61), 0.065, "silver", 8)
        # Six efficient diagonal spring turns on each visible rear shock.
        points = []
        for i in range(13):
            t = i / 12
            angle = t * math.tau * 4.5
            points.append(
                (
                    side * 0.52 + 0.09 * math.cos(angle),
                    -1.91 + t * 0.48 + 0.05 * math.sin(angle),
                    -0.61 + t * 1.09,
                )
            )
        _line(g, points, 0.022, "metal", 4)
    _soft_box(skin, (0, 0.52, -0.70), (1.72, 2.62, 0.19), "dark", 0.08)
    # Leg shield tapers behind the nose to leave the fixed knee/foot poses clear.
    _loft(
        skin,
        [
            (1.40, 0.28, 0.24, 0.38),
            (1.63, 0.54, 0.49, 0.73),
            (1.97, 0.67, 0.70, 0.91),
            (2.24, 0.74, 0.62, 0.85),
            (2.41, 0.80, 0.30, 0.62),
            (2.44, 0.81, 0.12, 0.39),
        ],
        "white",
        20,
    )
    for side in (-1, 1):
        _line(
            g,
            [(side * 0.42, 1.55, 1.0), (side * 0.59, 1.95, 1.31), (side * 0.46, 2.27, 1.27)],
            0.018,
            "metal",
            5,
        )
        for z in (0.28, 0.42, 0.56):
            g.box((side * 0.30, 2.422, z), (0.20, 0.035, 0.045), "dark")
        # Fork outboard of the complete swept tyre envelope; axle remains fixed.
        g.tube((side * 0.56, 2, -0.95), (side * 0.48, 1.49, 1.49), 0.075, "silver", 8)
        g.tube((side * 0.56, 2, -0.95), (side * 0.54, 1.84, -0.15), 0.12, "metal", 8)
    _fender(g, 2, -0.95, "white")
    _fender(g, -2, -0.95, "dark")
    g.tube((-0.60, 2, -0.95), (0.60, 2, -0.95), 0.10, "metal", 10)
    g.tube((0, 1.55, 0.85), (0, 1.1, 2.07), 0.10, "metal", 8)
    _loft(
        g,
        [
            (1.04, 2.06, 0.24, 0.13),
            (1.25, 2.09, 0.51, 0.23),
            (1.51, 2.06, 0.47, 0.21),
            (1.65, 2.02, 0.20, 0.11),
        ],
        "white",
        16,
    )
    # Flush original headlamp follows the upper front cowl; no copied signature.
    _soft_box(g, (0, 1.656, 2.03), (0.56, 0.045, 0.20), "dark", 0.035)
    _soft_box(g, (0, 1.684, 2.03), (0.47, 0.025, 0.12), "lamp", 0.025)
    _soft_box(g, (0, 1.19, 2.29), (0.46, 0.33, 0.035), "dark", 0.04)
    g.box((0, 1.19, 2.311), (0.34, 0.22, 0.015), "glassLight")
    g.tube((-0.85, 1.1, 2.1), (0.85, 1.1, 2.1), 0.065, "silver", 8)
    for side in (-1, 1):
        # These cylinders pass through the immutable hand IK target exactly.
        g.tube((side * 0.83, 1.1, 2.1), (side * 1.27, 1.1, 2.1), 0.10, "rubber", 10)
        g.tube((side * 0.82, 1.22, 2.09), (side * 1.25, 1.31, 2.05), 0.025, "silver", 6)
        g.tube((side * 0.78, 1.17, 2.19), (side * 1.04, 1.31, 2.74), 0.03, "silver", 6)
        # Offset each mirror around its stalk; all components remain original.
        mirror = Geometry()
        mirror.tube((side * 1.04, 1.223, 2.80), (side * 1.04, 1.211, 2.80), 0.17, "silver", 16)
        _append(g, mirror, lambda x, y, z: (x, y, z))
        g.box((side * 0.59, 2.21, 1.28), (0.13, 0.06, 0.20), "yellow")
    # Closed curved mirror bodies, offset to the immutable handlebar ends.
    for side in (-1, 1):
        detail = Geometry()
        _loft(
            detail,
            [
                (1.23, 2.80, 0.18, 0.13),
                (1.28, 2.80, 0.27, 0.18),
                (1.37, 2.80, 0.25, 0.17),
                (1.40, 2.80, 0.15, 0.10),
            ],
            "dark",
            12,
        )
        _append(g, detail, lambda x, y, z: (x + side * 1.04, y, z))
    for side in (-1, 1):
        _line(
            g,
            [(side * 0.43, -1.72, 0.70), (side * 0.57, -2.16, 1.29), (side * 0.57, -3.10, 1.29)],
            0.055,
            "metal",
            8,
        )
    for y in (-2.1, -2.55, -3.0):
        g.tube((-0.60, y, 1.31), (0.60, y, 1.31), 0.045, "silver", 8)
    _soft_box(g, (0, -2.65, 1.89), (1.78, 1.80, 1.12), "terracotta", 0.13)
    _soft_box(g, (0, -2.65, 2.49), (1.86, 1.88, 0.13), "dark", 0.10)
    _soft_box(g, (0, -2.65, 2.565), (1.73, 1.75, 0.07), "terracotta", 0.09)
    for side in (-1, 1):
        g.box((side * 0.893, -2.65, 1.98), (0.02, 1.32, 0.25), "cream")
        for y in (-3.23, -2.05):
            g.box((side * 0.905, y, 1.85), (0.035, 0.08, 0.65), "dark")
    for x in (-0.46, 0.46):
        g.box((x, -1.739, 2.46), (0.28, 0.045, 0.07), "silver")
    g.box((0, -3.57, 2.08), (0.28, 0.04, 0.21), "silver")
    _soft_box(g, (0, -2.623, 0.25), (0.60, 0.045, 0.20), "dark", 0.03)
    g.box((0, -2.653, 0.25), (0.48, 0.025, 0.12), "red")
    g.tube((0, -2.55, 0.05), (0, -2.98, -0.20), 0.04, "metal", 6)
    g.box((0, -3.005, -0.25), (0.60, 0.045, 0.30), "cream")
    _append_cut_skin(g, skin)
    obj = g.build("DeliveryMopedBody")
    obj["ArtOnly"] = True
    return obj


def _moped_wheel(Geometry):
    g = Geometry()
    n = 24
    # Watertight tyre: unlike the old 64 open edges, the inner belt is closed.
    profile = [
        (-0.225, 0.55),
        (-0.215, 0.73),
        (-0.15, 0.825),
        (-0.07, 0.85),
        (0.07, 0.85),
        (0.15, 0.825),
        (0.215, 0.73),
        (0.225, 0.55),
        (0.18, 0.51),
        (-0.18, 0.51),
    ]
    vertices = [
        (x, math.cos(i * math.tau / n) * r, math.sin(i * math.tau / n) * r)
        for x, r in profile
        for i in range(n)
    ]
    faces = []
    for row in range(len(profile)):
        for i in range(n):
            a = row * n + i
            b = row * n + (i + 1) % n
            c = ((row + 1) % len(profile)) * n + (i + 1) % n
            d = ((row + 1) % len(profile)) * n + i
            faces.append((a, b, c, d))
    g.mesh(vertices, faces, "rubber", True)
    # Closed one-piece alloy rim with real openings between the five spokes.
    for side in (-1, 1):
        ring = [
            (side * 0.18, 0.56),
            (side * 0.215, 0.56),
            (side * 0.215, 0.46),
            (side * 0.18, 0.46),
        ]
        v = [
            (x, math.cos(i * math.tau / n) * r, math.sin(i * math.tau / n) * r)
            for x, r in ring
            for i in range(n)
        ]
        f = [
            (
                row * n + i,
                row * n + (i + 1) % n,
                ((row + 1) % 4) * n + (i + 1) % n,
                ((row + 1) % 4) * n + i,
            )
            for row in range(4)
            for i in range(n)
        ]
        g.mesh(v, f, "silver", True)
        g.tube((side * 0.17, 0, 0), (side * 0.255, 0, 0), 0.17, "metal", 12)
        for i in range(5):
            a = i * math.tau / 5
            g.tube(
                (side * 0.21, math.cos(a) * 0.15, math.sin(a) * 0.15),
                (side * 0.21, math.cos(a + 0.16) * 0.50, math.sin(a + 0.16) * 0.50),
                0.055,
                "silver",
                5,
            )
    # A dark recessed brake disc reads through the open spokes, without an opaque rim cap.
    g.tube((-0.15, 0, 0), (-0.12, 0, 0), 0.38, "metal", 20)
    g.tube((-0.28, 0, 0), (0.28, 0, 0), 0.10, "silver", 10)
    return g.build("MopedWheel")


def _car_shell(Geometry, name, half, rear, front, axles, belt, cabin):
    g = Geometry()
    sections = [
        (rear, 0.76, 0.70),
        (rear + 0.25, 0.90, 0.91),
        (rear + 0.75, 0.98, 1.0),
        (-axles, 1.01, 1.0),
        (-1.5, 0.985, 1.0),
        (1.4, 0.985, 1.0),
        (axles, 1.01, 0.94),
        (front - 0.75, 0.98, 0.90),
        (front - 0.22, 0.88, 0.76),
        (front, 0.77, 0.66),
    ]
    v = []
    for y, w, h in sections:
        width = half * w
        top = belt * h
        points = [
            (-0.85 * width, -0.67),
            (0.85 * width, -0.67),
            (0.98 * width, -0.3),
            (width, 0.12),
            (width * 0.99, top * 0.57),
            (0.94 * width, top * 0.88),
            (0.76 * width, top + 0.05),
            (0, top + 0.15),
            (-0.76 * width, top + 0.05),
            (-0.94 * width, top * 0.88),
            (-0.99 * width, top * 0.57),
            (-width, 0.12),
            (-0.98 * width, -0.3),
        ]
        v.extend((x, y, z) for x, z in points)
    stride = 13
    f = []
    for row in range(len(sections) - 1):
        for i in range(stride):
            a = row * stride + i
            b = row * stride + (i + 1) % stride
            f.extend(((a, b, b + stride), (a, b + stride, a + stride)))
    for row, reverse in ((0, True), (len(sections) - 1, False)):
        center = len(v)
        y = sections[row][0]
        v.append((0, y, 0.2))
        for i in range(stride):
            a = row * stride + i
            b = row * stride + (i + 1) % stride
            f.append((center, b, a) if reverse else (center, a, b))
    g.mesh(v, f, "teal", True)
    obj = g.build(name + "Workpiece")
    for y in (-axles, axles):
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=28, radius=1.71, depth=12, location=(0, y, -1.15), rotation=(0, math.pi / 2, 0)
        )
        cut = bpy.context.object
        mod = obj.modifiers.new("Fixed actual wheel opening", "BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.object = cut
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(cut, do_unlink=True)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, (cabin[0] + cabin[1]) / 2, 2.8))
    cut = bpy.context.object
    cut.scale = (half * 1.65, cabin[1] - cabin[0], 4.65)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    mod = obj.modifiers.new("Actual visible cabin", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cut
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cut, do_unlink=True)
    result = Geometry()
    mesh = obj.data
    first = len(result.faces)
    result.mesh(
        [tuple(v.co) for v in mesh.vertices], [tuple(p.vertices) for p in mesh.polygons], "teal"
    )
    for i, p in enumerate(mesh.polygons):
        result.smooth[first + i] = p.use_smooth
    bpy.data.objects.remove(obj, do_unlink=True)
    return result


def _car_roof(g, back, front, width, z, material="teal"):
    # Thin curved roof with a distinct outer skin and matching underside.
    n = 10
    vertices = []
    for dz in (0, -0.14):
        for y in (back, front):
            for i in range(n + 1):
                x = -width + 2 * width * i / n
                vertices.append((x, y, z + 0.14 * (1 - (x / width) ** 2) + dz))
    s = n + 1
    faces = []
    for i in range(n):
        faces.extend(
            (
                (i, i + 1, s + i + 1, s + i),
                (2 * s + i, 3 * s + i, 3 * s + i + 1, 2 * s + i + 1),
                (i, 2 * s + i, 2 * s + i + 1, i + 1),
                (s + i, s + i + 1, 3 * s + i + 1, 3 * s + i),
            )
        )
    faces.extend(((0, s, 3 * s, 2 * s), (n, 2 * s + n, 3 * s + n, s + n)))
    g.mesh(vertices, faces, material, True)


def _arch_lip(g, x, y):
    # One closed swept strip shares adjacent vertices. Separate capped tubes
    # would spend 1,280 triangles on four tiny wheel-opening rims alone.
    n = 16
    vertices = []
    for dx, radius in ((-0.055, 1.735), (0.055, 1.735), (0.055, 1.795), (-0.055, 1.795)):
        for i in range(n + 1):
            a = 0.12 + i * (math.pi - 0.24) / n
            vertices.append((x + dx, y + math.cos(a) * radius, -1.15 + math.sin(a) * radius))
    stride = n + 1
    faces = []
    for row in range(4):
        for i in range(n):
            faces.append(
                (
                    row * stride + i,
                    row * stride + i + 1,
                    ((row + 1) % 4) * stride + i + 1,
                    ((row + 1) % 4) * stride + i,
                )
            )
    faces.extend(
        ((0, stride, 2 * stride, 3 * stride), (n, 3 * stride + n, 2 * stride + n, stride + n))
    )
    g.mesh(vertices, faces, "dark", True)


def _small_car(Geometry, van=False):
    name = "ParkedVanBody" if van else "ParkedHatchBody"
    half = 3.70 if van else 3.54
    rear = -6.85 if van else -5.95
    front = 6.85 if van else 5.95
    axle = 4.6 if van else 3.5
    belt = 1.52 if van else 1.25
    back = 1.0 if van else -4.8
    hood = 6.1 if van else 2.8
    g = _car_shell(Geometry, name, half, rear, front, axle, belt, (back, hood))
    roof_z = 4.35 if van else 3.18
    roof_back = 1.12 if van else -3.88
    roof_front = 4.38 if van else 0.88
    upper_width = 3.18 if van else 2.72
    lower_width = half - 0.1
    _car_roof(g, roof_back, roof_front, upper_width, roof_z)
    pane(
        g,
        [
            (-lower_width, hood, belt + 0.06),
            (lower_width, hood, belt + 0.06),
            (upper_width, roof_front, roof_z),
            (-upper_width, roof_front, roof_z),
        ],
        "glass",
        0.035,
    )
    if not van:
        pane(
            g,
            [
                (-lower_width, back, belt + 0.08),
                (-upper_width, roof_back, roof_z),
                (upper_width, roof_back, roof_z),
                (lower_width, back, belt + 0.08),
            ],
            "glass",
            0.035,
        )
    for side in (-1, 1):
        split = 1.14 if van else -0.70
        side_low = side * (half - 0.10)
        side_high = side * upper_width
        # Independent door panes: a central pillar has real material thickness.
        points = [
            (side_low, hood - 0.13, belt + 0.1),
            (side_low, back + 0.12, belt + 0.1),
            (side_high, roof_back + 0.10, roof_z - 0.04),
            (side_high, roof_front - 0.10, roof_z - 0.04),
        ]
        pane(g, points, "glass", 0.035)
        for a, b in (
            ((side_low, hood, belt + 0.05), (side_high, roof_front, roof_z)),
            ((side_low, back, belt + 0.05), (side_high, roof_back, roof_z)),
            ((side_low, split, belt + 0.05), (side_high, split, roof_z)),
        ):
            g.tube(a, b, 0.065, "teal" if a[1] != split else "dark", 6)
        g.tube((side_low, back, belt + 0.04), (side_low, hood, belt + 0.04), 0.035, "dark", 6)
        for y in ((1.15, 5.8) if van else (-4.5, -0.7, 2.5)):
            g.tube(
                (side * (half + 0.008), y, -0.38),
                (side * (half - 0.15), y, belt - 0.02),
                0.018,
                "dark",
                5,
            )
        for y in ((2.4,) if van else (-1.6, 1.4)):
            g.box((side * (half + 0.025), y, belt - 0.27), (0.06, 0.54, 0.1), "silver")
        g.tube(
            (side * (half - 0.15), roof_front + 0.40, belt + 0.50),
            (side * (half + 0.28), roof_front + 0.52, belt + 0.58),
            0.055,
            "dark",
            6,
        )
        _soft_box(
            g,
            (side * (half + 0.38), roof_front + 0.53, belt + 0.67),
            (0.38, 0.65, 0.35),
            "teal",
            0.07,
        )
        g.box((side * (half + 0.38), roof_front + 0.20, belt + 0.67), (0.28, 0.025, 0.22), "silver")
        # Flushed lamp panels lie on the narrow terminal face, within its actual width.
        g.box((side * 1.82, front + 0.035, 0.62 if van else 0.48), (1.18, 0.045, 0.43), "dark")
        g.box((side * 1.82, front + 0.062, 0.64 if van else 0.49), (1.02, 0.025, 0.29), "white")
        if not van:
            g.box((side * 2.24, rear - 0.035, 0.47), (0.69, 0.045, 0.35), "red")
        # Deliberately simple manufactured arches; wheel opening is cut in shell.
        for y in (-axle, axle):
            _arch_lip(g, side * (half + 0.03), y)

    # Manufactured cowl and belt panels join the glazing to the lower shell.
    g.box((0, hood + 0.07, belt - 0.015), (lower_width * 2 + 0.10, 0.48, 0.25), "teal")
    for side in (-1, 1):
        _extrude(
            g,
            [
                (side * (half - 0.10), belt + 0.11),
                (side * (half - 0.10), belt - 0.30),
                (side * (half - 0.46), belt - 0.35),
                (side * (half - 0.45), belt + 0.06),
            ],
            back,
            hood,
            1,
            "teal",
        )
        if not van:
            pane(
                g,
                [
                    (side * (half - 0.08), back - 0.02, belt + 0.05),
                    (side * (half - 0.08), back + 0.33, belt + 0.05),
                    (side * (upper_width + 0.015), roof_back + 0.30, roof_z),
                    (side * (upper_width + 0.015), roof_back - 0.05, roof_z),
                ],
                "teal",
                0.05,
            )
    if not van:
        pane(
            g,
            [
                (-3.0, rear, 0.85),
                (3.0, rear, 0.85),
                (lower_width, back, belt + 0.10),
                (-lower_width, back, belt + 0.10),
            ],
            "teal",
            0.10,
        )
    # Hollow visible cabin and a small original dashboard/seats.
    g.box((0, (back + hood) / 2, -0.40), (half * 1.60, hood - back, 0.14), "dark")
    _soft_box(g, (0, hood - 0.62, belt - 0.1), (5.8, 0.9, 0.48), "dark", 0.09)
    for x in (-1.35, 1.35):
        _soft_box(g, (x, 2.4 if van else -0.4, 0.47), (1.8, 1.7, 0.32), "rubber", 0.10)
        _soft_box(g, (x, 1.55 if van else -1.25, 1.26), (1.8, 0.30, 1.55), "rubber", 0.10)
    if not van:
        g.box((0, -3.15, 0.43), (5.2, 1.1, 0.38), "rubber")
    for y in (rear - 0.07, front + 0.07):
        _soft_box(g, (0, y, -0.30), (half * 1.72, 0.24, 0.34), "dark", 0.08)
    for z in (0.02, 0.20, 0.38):
        g.box((0, front + 0.065, z), (2.65, 0.04, 0.055), "dark")
    g.box((0, rear - 0.09, 0.35), (1.70, 0.025, 0.37), "cream")
    if van:
        # Cargo enclosure is a hollow metal body, not a solid block behind glazing.
        for side in (-1, 1):
            g.box((side * 3.60, -2.83, 2.65), (0.17, 7.62, 3.35), "teal")
            _soft_box(g, (side * 3.70, -2.85, 2.66), (0.035, 6.6, 2.50), "metal", 0.02)
            g.box((side * 3.724, -2.85, 2.68), (0.02, 6.25, 2.18), "teal")
            for y in (-5.85, -0.1):
                g.tube((side * 3.74, y, 1.4), (side * 3.74, y, 3.9), 0.018, "dark", 5)
            g.box((side * 3.76, -0.65, 2.1), (0.04, 0.6, 0.1), "silver")
        _soft_box(g, (0, -2.84, 4.38), (7.22, 7.72, 0.24), "teal", 0.10)
        g.box((0, -6.68, 2.60), (7.18, 0.15, 3.35), "teal")
        g.box((0, 0.93, 2.60), (7.18, 0.12, 3.35), "teal")
        for x in (-1.80, 1.80):
            _soft_box(g, (x, -6.773, 2.61), (3.25, 0.035, 2.83), "metal", 0.035)
            g.box((x, -6.80, 2.63), (2.96, 0.02, 2.53), "teal")
        g.tube((0, -6.83, 1.08), (0, -6.83, 4.23), 0.025, "dark", 5)
        for side in (-1, 1):
            g.box((side * 3.1, -6.84, 2.0), (0.34, 0.045, 1.2), "red")
        for x in (-0.28, 0.28):
            g.box((x, -6.86, 2.32), (0.09, 0.03, 0.44), "dark")
    obj = paint(g.build(name))
    obj["ArtOnly"] = True
    return obj


def _bus_seat(g, x, y, height=1.8):
    # Shaped cushion, tapered top backrest and one pedestal; no hidden frames.
    _extrude(
        g,
        [(x + u, y + v) for u, v in _outline(1.68, 1.55, 0.12)],
        height - 0.19,
        height + 0.03,
        2,
        "navy",
    )
    profile = [
        (x - 0.84, height - 0.095),
        (x + 0.84, height - 0.095),
        (x + 0.84, height + 1.24),
        (x + 0.65, height + 1.455),
        (x - 0.65, height + 1.455),
        (x - 0.84, height + 1.24),
    ]
    _extrude(g, profile, y - 0.83, y - 0.63, 1, "navy")
    g.box((x, y, 1.05), (0.38, 0.55, 0.55), "metal")


def _steering_rim(g):
    # A shared closed torus avoids 16 invisible end caps and funds the column.
    n = 16
    m = 5
    vertices = []
    for i in range(n):
        a = i * math.tau / n
        c, s = math.cos(a), math.sin(a)
        for j in range(m):
            b = j * math.tau / m
            u, v = math.cos(b) * 0.045, math.sin(b) * 0.045
            vertices.append(
                (
                    -2.4 + 0.53 * c + u * c,
                    12.65 + 0.10 * s + u * 0.2425 * s + v * 0.9701,
                    2.33 + 0.40 * s + u * 0.9701 * s - v * 0.2425,
                )
            )
    faces = [
        (i * m + j, ((i + 1) % n) * m + j, ((i + 1) % n) * m + (j + 1) % m, i * m + (j + 1) % m)
        for i in range(n)
        for j in range(m)
    ]
    g.mesh(vertices, faces, "rubber", True)


def _bus(Geometry):
    g = Geometry()
    half = 4.75
    length = 15.5
    roof = 6.85
    doors = (11, -1)
    g.box((0, 0, 0.7), (7.8, 27, 0.15), "floorTile")
    _saloon_side(g, half, length, roof, doors, (-10, 10), "teal")
    removed = []
    for i, face in enumerate(g.faces):
        points = [g.vertices[j] for j in face]
        if g.materials[i] == "yellow" and all(
            4.68 < x < 4.75 and -0.16 < y < 0.16 and 0.98 < z < 1.12 for x, y, z in points
        ):
            removed.append(i)
    for i in reversed(removed):
        del g.faces[i]
        del g.materials[i]
        del g.smooth[i]
    _extrude(g, _outline(9.36, 30.8, 0.70), 6.82, 7.0, 2, "cream")
    # Distinct flat-front city bus: original vertical screen, route board at the
    # exact existing static-station anchor, not the trolley's higher small panel.
    _nose(g, 4.63, 15.35, -0.5, 2.35, "teal", 0.62, 1.65)
    g.box((0, 15.31, 2.44), (8.5, 0.28, 0.26), "cream")
    _glass(
        g, [(-4.18, 15.46, 2.52), (4.18, 15.46, 2.52), (4.18, 15.18, 4.90), (-4.18, 15.18, 4.90)]
    )
    g.box((0, 15.25, 5.30), (8.8, 0.60, 0.90), "dark")
    _glass(
        g, [(-4.18, 15.34, 5.73), (4.18, 15.34, 5.73), (4.18, 15.10, 6.48), (-4.18, 15.10, 6.48)]
    )
    g.box((0, 15.11, 6.65), (8.6, 0.40, 0.40), "cream")
    for side in (-1, 1):
        # Closed chamfer glazing joins the side band to the front screen.
        _glass(
            g,
            [
                (side * 4.62, 14.73, 2.52),
                (side * 4.18, 15.46, 2.52),
                (side * 4.18, 15.10, 6.48),
                (side * 4.62, 14.37, 6.48),
            ],
        )
        pane(
            g,
            [
                (side * 4.62, 14.37, 6.48),
                (side * 4.18, 15.10, 6.48),
                (side * 4.18, 15.10, 6.84),
                (side * 4.62, 14.37, 6.84),
            ],
            "cream",
            0.10,
        )
        _extrude(
            g,
            [
                (15.47, 2.42),
                (15.18, 4.98),
                (15.10, 6.58),
                (14.80, 6.58),
                (14.94, 4.95),
                (15.21, 2.42),
            ],
            side * 4.29 - 0.095,
            side * 4.29 + 0.095,
            0,
            "cream",
        )
        _soft_box(g, (side * 3.55, 15.39, 1.25), (0.66, 0.09, 1.05), "dark", 0.08)
        for z, m in ((1.00, "white"), (1.35, "lamp"), (1.63, "yellow")):
            g.box((side * 3.55, 15.447, z), (0.46, 0.025, 0.18), m)
        _line(
            g,
            [(side * 4.32, 13.1, 4.4), (side * 5.0, 13.6, 4.5), (side * 5.05, 14.5, 4.45)],
            0.055,
            "dark",
            6,
        )
        _soft_box(g, (side * 5.05, 14.55, 4.03), (0.38, 0.55, 0.80), "dark", 0.09)
        g.box((side * 5.05, 14.84, 4.03), (0.28, 0.025, 0.63), "silver")
        _line(g, [(side * 0.75, 15.49, 2.6), (side * 2.3, 15.31, 4.0)], 0.025, "metal", 5)
    g.box((0, 15.43, -0.36), (8.8, 0.23, 0.30), "dark")
    # Rear engine enclosure ends behind the last seat, with proper window depth.
    # Append a separately mirrored rear piece.
    rear = Geometry()
    _nose(rear, 4.63, 15.35, -0.5, 2.35, "teal", 0.62, 1.65)
    _append(g, rear, lambda x, y, z: (x, -y, z))
    _glass(
        g,
        [(-4.10, -15.28, 2.62), (4.10, -15.28, 2.62), (4.10, -15.28, 6.28), (-4.10, -15.28, 6.28)],
        vector=(0, 0.055, 0),
    )
    g.box((0, -15.33, 6.54), (8.6, 0.24, 0.55), "cream")
    g.box((0, -15.23, 2.48), (8.5, 0.28, 0.35), "cream")
    for side in (-1, 1):
        _glass(
            g,
            [
                (side * 4.62, -14, 2.62),
                (side * 4.10, -15.28, 2.62),
                (side * 4.10, -15.28, 6.28),
                (side * 4.62, -14, 6.28),
            ],
        )
        pane(
            g,
            [
                (side * 4.62, -14, 6.28),
                (side * 4.10, -15.28, 6.28),
                (side * 4.10, -15.28, 6.84),
                (side * 4.62, -14, 6.84),
            ],
            "cream",
            0.10,
        )
    for side in (-1, 1):
        g.box((side * 4.35, -15.31, 4.40), (0.25, 0.22, 4.20), "cream")
        _soft_box(g, (side * 3.50, -15.37, 1.22), (0.57, 0.08, 1.23), "dark", 0.06)
        for z, m in ((0.88, "red"), (1.23, "yellow"), (1.58, "red")):
            g.box((side * 3.50, -15.421, z), (0.42, 0.025, 0.21), m)
        for z in (0.55, 0.76, 0.97, 1.18, 1.39):
            g.box((side * 2.00, -15.42, z), (1.40, 0.03, 0.055), "dark")
    g.box((0, -15.43, -0.36), (8.8, 0.23, 0.30), "dark")
    g.box((0, -15.43, 1.48), (1.8, 0.03, 0.43), "cream")
    for x in (-2.15, 2.15):
        for y in (6, 2, -2, -6, -10):
            _bus_seat(g, x, y)
    _bus_seat(g, -2.4, 11.5, 1.50)
    _soft_box(g, (-2.0, 13.55, 2.31), (4.55, 1.0, 0.65), "dark", 0.09)
    g.box((-2.4, 13.22, 2.66), (1.30, 0.30, 0.025), "glassLight")
    # A compact steering rim is cosmetic, with no extra constraint or forces.
    _steering_rim(g)
    g.tube((-2.4, 12.65, 2.33), (-2.4, 13.40, 2.10), 0.07, "metal", 6)
    for angle in (0, math.pi, math.pi * 1.5):
        g.tube(
            (-2.4, 12.65, 2.33),
            (
                -2.4 + 0.49 * math.cos(angle),
                12.65 + 0.092 * math.sin(angle),
                2.33 + 0.37 * math.sin(angle),
            ),
            0.045,
            "dark",
            6,
        )
    g.tube((-2.4, 12.60, 2.33), (-2.4, 12.73, 2.33), 0.13, "dark", 4)
    # Left cab partition only: the right-hand door by y11 must remain open.
    _glass(g, [(-4.3, 9.2, 0.85), (-1.2, 9.2, 0.85), (-1.2, 9.2, 6.5), (-4.3, 9.2, 6.5)])
    for x in (-3.3, 3.3):
        for y in (-10.8, -3.5, 7.5):
            g.tube((x, y, 0.78), (x, y, 6.44), 0.045, "yellow", 6)
        g.tube((x, -12.1, 6.25), (x, 9.3, 6.25), 0.045, "yellow", 6)
    for y in (-9, -1, 7):
        for x in (-1.95, 1.95):
            g.box((x, y, 6.79), (0.43, 3.2, 0.025), "lamp")
    for y in (-6.5, 4.5):
        _soft_box(g, (0, y, 7.05), (4.4, 3.0, 0.10), "metal", 0.04)
        for x in (-1.2, 0, 1.2):
            g.box((x, y, 7.11), (0.12, 2.3, 0.02), "dark")
    obj = paint(g.build("ParkedBusBody"))
    obj["ArtOnly"] = True
    obj["CabinFloorTop"] = 0.775
    obj["CabinRoofUnderside"] = 6.82
    return obj


def _guard(objects, limit):
    total = 0
    for obj in objects:
        obj.data.calc_loop_triangles()
        total += len(obj.data.loop_triangles)
    if total > limit:
        raise ValueError(f"Small vehicle raw triangle cap exceeded: {total}>{limit}")
    return objects


def build_moped(Geometry):
    return _guard([_moped(Geometry), _moped_wheel(Geometry)], 5000)


def build_street(Geometry):
    return _guard([_small_car(Geometry), _small_car(Geometry, True), _bus(Geometry)], 9000)


def build_vehicles(Geometry):
    """Compatibility alias: keep the two existing shared/legacy meshes once."""
    from asset_library.quality_vehicles import sedan, wheel

    return [sedan(Geometry), wheel(Geometry)] + build_moped(Geometry)


def build(Geometry):
    return _guard(build_moped(Geometry) + build_street(Geometry), 14000)
