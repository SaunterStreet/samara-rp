"""Original ten-car body library for Goal8; no downloaded mesh or real marque.

Authoring: Blender +Y forward, +Z up, one unit = one stud. Every body clears
the accepted hubs at (+/-3.6, +/-4, -1.15), with radius1.5. These are cosmetic
meshes only: this module never changes chassis, mass, seats or physics tuning.

Integration: add ``build(Geometry)`` to the normal quality_objects list BEFORE
the existing atlas unwrap/export loop. Existing CarWheel can be reused unchanged.
"""

import math
from dataclasses import dataclass

import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from asset_library.quality_commercial import bevel
from asset_library.quality_vehicles import pane


@dataclass(frozen=True)
class Design:
    name: str
    style: str
    rear: float
    front: float
    width: float
    belt: float
    roof: float
    roof_back: float
    roof_front: float
    glass_back: float
    glass_front: float
    doors: int
    lamps: str


# Each entry has an independently authored silhouette, not a paint/scale variant.
# Width and longitudinal hubs remain compatible with the accepted chassis.
DESIGNS = (
    Design(
        "VolnaClassicBody",
        "classic",
        -7.10,
        7.05,
        3.76,
        1.60,
        3.28,
        -2.65,
        0.80,
        -4.4,
        3.25,
        4,
        "round",
    ),
    Design(
        "YantarHatchBody",
        "hatch",
        -6.35,
        6.65,
        3.78,
        1.52,
        3.43,
        -4.30,
        0.85,
        -5.6,
        3.20,
        5,
        "vertical",
    ),
    Design(
        "VolnaSedanBody",
        "sedan",
        -7.45,
        7.40,
        3.90,
        1.62,
        3.20,
        -2.80,
        0.72,
        -4.9,
        3.50,
        4,
        "projector",
    ),
    Design(
        "BeregWagonBody",
        "wagon",
        -7.55,
        7.05,
        3.88,
        1.64,
        3.44,
        -5.35,
        0.82,
        -6.7,
        3.35,
        5,
        "horizontal",
    ),
    Design(
        "GranitCoupeBody",
        "coupe",
        -7.05,
        7.45,
        3.90,
        1.46,
        3.04,
        -2.15,
        1.08,
        -4.9,
        3.85,
        2,
        "round_pair",
    ),
    Design(
        "TerekCrossoverBody",
        "crossover",
        -7.00,
        7.00,
        3.98,
        1.88,
        3.89,
        -4.35,
        0.60,
        -5.9,
        3.40,
        5,
        "split",
    ),
    Design(
        "TaigaSUVBody", "suv", -7.25, 7.10, 3.94, 1.98, 4.10, -5.70, 2.28, -6.25, 3.15, 5, "square"
    ),
    Design(
        "LadogaExecutiveBody",
        "executive",
        -7.85,
        7.80,
        3.98,
        1.72,
        3.30,
        -3.15,
        0.65,
        -5.25,
        3.65,
        4,
        "blade",
    ),
    Design(
        "StrizhSportBody",
        "sport",
        -7.40,
        7.80,
        3.98,
        1.19,
        2.84,
        -1.70,
        1.15,
        -4.75,
        4.05,
        2,
        "blade",
    ),
    Design(
        "KurganVanBody", "van", -7.65, 7.05, 3.91, 1.85, 4.62, -7.00, 2.55, -7.35, 4.65, 3, "square"
    ),
)


def interpolate(a, b, t):
    return tuple(u + (v - u) * t for u, v in zip(a, b))


def line(g, points, radius=0.022, material="dark", sides=5):
    for a, b in zip(points, points[1:]):
        if (Vector(a) - Vector(b)).length > 0.001:
            g.tube(a, b, radius, material, sides)


def pillar(g, a, b, material="teal", width=0.22, depth=0.12):
    """Pressed rectangular pillar; avoids the old external roll-cage tube look."""
    a, b = Vector(a), Vector(b)
    axis = (b - a).normalized()
    cross = axis.cross(Vector((0, 0, 1)))
    if cross.length < 0.01:
        cross = Vector((1, 0, 0))
    cross.normalize()
    thickness = axis.cross(cross).normalized()
    vertices = [
        tuple(p + cross * i * width / 2 + thickness * j * depth / 2)
        for p in (a, b)
        for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))
    ]
    g.mesh(
        vertices,
        [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)],
        material,
    )


def cutter_materials(cutter, target):
    """Keep Boolean cut faces on the dark inner liner, not material slot0 plaster."""
    for material in target.data.materials:
        cutter.data.materials.append(material)
    index = target.data.materials.find("dark")
    for polygon in cutter.data.polygons:
        polygon.material_index = index


def curved_pane(g, corners, outward, bulge=0.10, material="glass"):
    """One closed, gently curved glazing surface with shared grid normals."""
    a, b, c, d = map(Vector, corners)
    normal = Vector(outward).normalized()
    columns, rows = 8, 3
    vertices = []
    for thickness in (0, -0.025):
        for row in range(rows + 1):
            v = row / rows
            left, right = a.lerp(d, v), b.lerp(c, v)
            for col in range(columns + 1):
                u = col / columns
                crown = bulge * math.sin(u * math.pi) * math.sin(v * math.pi)
                vertices.append(tuple(left.lerp(right, u) + normal * (crown + thickness)))
    stride, layer = columns + 1, (columns + 1) * (rows + 1)
    faces = []
    for row in range(rows):
        for col in range(columns):
            i = row * stride + col
            faces.extend(
                (
                    (i, i + 1, i + stride + 1, i + stride),
                    (i + layer, i + layer + stride, i + layer + stride + 1, i + layer + 1),
                )
            )
    for row in range(rows):
        for col in (0, columns):
            a0, b0 = row * stride + col, (row + 1) * stride + col
            faces.append((a0, b0, b0 + layer, a0 + layer))
    for row in (0, rows):
        for col in range(columns):
            i = row * stride + col
            faces.append((i, i + layer, i + layer + 1, i + 1))
    g.mesh(vertices, faces, material, True)


def square_arch_cutter(y):
    profile = [
        (-1.82, -4),
        (-1.82, -0.05),
        (-1.68, 0.34),
        (-1.28, 0.70),
        (1.28, 0.70),
        (1.68, 0.34),
        (1.82, -0.05),
        (1.82, -4),
    ]
    vertices = [(x, y + yy, z) for x in (-6, 6) for yy, z in profile]
    n = len(profile)
    faces = [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    mesh = bpy.data.meshes.new("Square arch tool")
    mesh.from_pydata(vertices, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("Square arch tool", mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def sport_intake_cutter(d):
    outline = [
        (math.cos(i * math.tau / 40) * 2.28, -0.06 + math.sin(i * math.tau / 40) * 0.43)
        for i in range(40)
    ]
    vertices = [(x, y, z) for y in (d.front - 1.5, d.front + 1.0) for x, z in outline]
    n = len(outline)
    faces = [tuple(reversed(range(n))), tuple(range(n, n * 2))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    mesh = bpy.data.meshes.new("Original oval intake cutter")
    mesh.from_pydata(vertices, [], faces)
    obj = bpy.data.objects.new("Original oval intake cutter", mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def square_arch_lip(g, side, y, width):
    # Chamfered aperture: the real tyre still clears, the silhouette is squared.
    path = [
        (-1.82, -0.55),
        (-1.82, -0.05),
        (-1.68, 0.34),
        (-1.28, 0.70),
        (1.28, 0.70),
        (1.68, 0.34),
        (1.82, -0.05),
        (1.82, -0.55),
    ]
    for a, b in zip(path, path[1:]):
        ay, az = a
        by, bz = b
        tangent = Vector((by - ay, bz - az)).normalized()
        ny, nz = -tangent.y * 0.12, tangent.x * 0.12
        vertices = [
            (side * (width + xx), y + yy + sign * ny, zz + sign * nz)
            for xx in (-0.04, 0.15)
            for yy, zz in (a, b)
            for sign in (-1, 1)
        ]
        g.mesh(
            vertices,
            [(0, 2, 3, 1), (4, 5, 7, 6), (0, 4, 6, 2), (1, 3, 7, 5), (0, 1, 5, 4), (2, 6, 7, 3)],
            "dark",
        )


def arch_lip(g, side, y, width, dark=False):
    """A real narrow fender lip, never a solid disk covering the wheel hole."""
    count = 20
    outer, inner = 1.79, 1.69
    points = []
    for x in (side * (width - 0.10), side * (width + 0.04)):
        for radius in (inner, outer):
            for i in range(count + 1):
                angle = 0.34 + (math.pi - 0.68) * i / count
                points.append((x, y + math.cos(angle) * radius, -1.15 + math.sin(angle) * radius))
    stride = count + 1
    faces = []
    for i in range(count):
        faces.extend(
            (
                (i, i + 1, stride + i + 1, stride + i),
                (2 * stride + i, 3 * stride + i, 3 * stride + i + 1, 2 * stride + i + 1),
                (stride + i, stride + i + 1, 3 * stride + i + 1, 3 * stride + i),
                (i, 2 * stride + i, 2 * stride + i + 1, i + 1),
            )
        )
    faces.extend(
        (
            (0, stride, 3 * stride, 2 * stride),
            (count, 2 * stride + count, 3 * stride + count, stride + count),
        )
    )
    g.mesh(points, faces, "dark" if dark else "teal", True)


def _section_samples(sections):
    result = []
    for i, (y0, w0, h0) in enumerate(sections[:-1]):
        y1, w1, h1 = sections[i + 1]
        result.append((y0, w0, h0))
        if y1 <= 2.5 and y0 >= sections[0][0] + 0.5:
            continue
        before = sections[max(0, i - 1)]
        after = sections[min(len(sections) - 1, i + 2)]
        values = []
        for channel in (1, 2):
            a, b = sections[i][channel], sections[i + 1][channel]
            m0 = (sections[i + 1][channel] - before[channel]) / (y1 - before[0])
            m1 = (after[channel] - sections[i][channel]) / (after[0] - y0)
            t, distance = 0.5, y1 - y0
            value = (
                (2 * t**3 - 3 * t**2 + 1) * a
                + (t**3 - 2 * t**2 + t) * distance * m0
                + (-2 * t**3 + 3 * t**2) * b
                + (t**3 - t**2) * distance * m1
            )
            values.append(value)
        result.append(((y0 + y1) / 2, *values))
    result.append(sections[-1])
    return result


def _upper_profile(points):
    result = []
    for i, point in enumerate(points):
        result.append(point)
        if not 6 <= i < 14:
            continue
        p0, p1, p2, p3 = points[i - 1], point, points[i + 1], points[i + 2]
        t = 0.5
        result.append(
            tuple(
                0.5
                * (
                    2 * b
                    + (-a + c) * t
                    + (2 * a - 5 * b + 4 * c - d) * t * t
                    + (-a + 3 * b - 3 * c + d) * t * t * t
                )
                for a, b, c, d in zip(p0, p1, p2, p3)
            )
        )
    return result


def _rounded_lens(points, fraction=0.12):
    result = []
    for i, point in enumerate(points):
        before, after = points[i - 1], points[(i + 1) % len(points)]
        a = tuple(v + (u - v) * fraction for u, v in zip(before, point))
        b = tuple(v + (u - v) * fraction for u, v in zip(after, point))
        for t in (0, 0.5, 1):
            result.append(
                tuple(
                    (1 - t) ** 2 * u + 2 * (1 - t) * t * v + t * t * w
                    for u, v, w in zip(a, point, b)
                )
            )
    return result


def _cut_front_pocket(obj, d, outline, recess):
    surface = BVHTree.FromPolygons(
        [v.co.copy() for v in obj.data.vertices], [tuple(p.vertices) for p in obj.data.polygons]
    )
    for x, z in outline:
        support, normal, _, _ = surface.ray_cast(
            Vector((x, d.front + 8, z)), Vector((0, -1, 0)), 32
        )
        if support is None or normal.y < 0.65:
            raise ValueError(d.name + " front aperture crosses the bonnet/outer silhouette")
    cx = sum(x for x, z in outline) / len(outline)
    cz = sum(z for x, z in outline) / len(outline)
    hit, _, _, _ = surface.ray_cast(Vector((cx, d.front + 8, cz)), Vector((0, -1, 0)), 32)
    if hit is None:
        raise ValueError(d.name + " front pocket has no supporting skin")
    curve = 0.04 if d.style in ("classic", "suv", "van") else 0.38
    base = hit.y + curve * (cx / 3.5) ** 2
    n = len(outline)
    vertices = [
        (x, base - curve * (x / 3.5) ** 2 + offset, z)
        for offset in (0.85, -recess)
        for x, z in outline
    ]
    vertices += [(cx, hit.y + 0.85, cz), (cx, hit.y - recess, cz)]
    faces = [(i, (i + 1) % n, 2 * n) for i in range(n)]
    faces += [(i + n, 2 * n + 1, (i + 1) % n + n) for i in range(n)]
    faces += [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    mesh = bpy.data.meshes.new("Original recessed front pocket")
    mesh.from_pydata(vertices, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    cutter = bpy.data.objects.new("Original recessed front pocket", mesh)
    bpy.context.collection.objects.link(cutter)
    cutter_materials(cutter, obj)
    bpy.context.view_layer.objects.active = obj
    mod = obj.modifiers.new("Recessed front aperture", "BOOLEAN")
    mod.operation, mod.object = "DIFFERENCE", cutter
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter, do_unlink=True)


def cut_lamp_pockets(obj, d):
    if d.style in ("sedan", "hatch", "wagon", "executive", "sport"):
        for side in (-1, 1):
            if d.style == "sport":
                outline = [
                    (side * 1.56, 0.43),
                    (side * 2.77, 0.53),
                    (side * 2.71, 0.71),
                    (side * 1.75, 0.64),
                ]
            else:
                x, z = side * (2.4 if d.style == "executive" else 2.25), d.belt * 0.54
                width = 1.50
                outline = [
                    (x - side * (width / 2 + 0.05), z - 0.24),
                    (x + side * (width / 2 + 0.05), z - 0.15),
                    (x + side * (width / 2 + 0.05), z + 0.41),
                    (x - side * (width / 2 + 0.05), z + 0.25),
                ]
            _cut_front_pocket(obj, d, _rounded_lens(outline, 0.10), 0.20)
    if d.style != "sport":
        classic = d.style == "classic"
        square = d.style in ("suv", "van")
        width = 2.8 if d.style == "executive" else 2.7 if classic else 2.5
        height = (
            0.50
            if d.style == "coupe"
            else 1.12 if d.style == "executive" else 0.84 if square else 0.70
        )
        _cut_front_pocket(
            obj,
            d,
            round_outline(
                0, 0.54 if d.style == "coupe" else d.belt * 0.54, width + 0.1, height + 0.1, 0.18
            ),
            0.22,
        )
    if d.style == "crossover":
        for side in (-1, 1):
            x, z = side * 2.25, d.belt * 0.54
            _cut_front_pocket(obj, d, round_outline(x, z + 0.4, 1.43, 0.19, 0.06), 0.15)
            _cut_front_pocket(
                obj, d, round_outline(x + side * 0.1, z - 0.25, 0.98, 0.67, 0.14), 0.20
            )


def shell(Geometry, d):
    """Sculpted lower shell with exact Boolean wheel apertures and an open cabin."""
    g = Geometry()
    sporty = d.style in ("sport", "coupe")
    upright = d.style in ("suv", "van")
    rounded = d.style not in ("classic", "suv", "van")
    sections = (
        (d.rear, 0.79 if rounded else 0.91, 0.82),
        (d.rear + 0.25, 0.89 if rounded else 0.98, 0.94),
        (d.rear + 0.72, 0.97, 0.99),
        (-4.6, 1.035 if rounded else 1, 1.03),
        (-3.2, 1.015 if rounded else 1, 1.03),
        (-1.5, 0.965 if rounded else 1, 1.02),
        (1.3, 0.965 if rounded else 1, 1.02),
        (3.1, 1.01 if rounded else 1, 1),
        (4.4, 1.03 if rounded else 1, 0.96),
        (d.front - 0.85, 0.98, 0.87 if sporty else 0.96),
        (d.front - 0.32, 0.89 if rounded else 0.97, 0.71 if sporty else 0.90),
        (d.front, 0.82 if sporty else 0.88 if rounded else 0.91, 0.58 if sporty else 0.82),
    )
    if rounded:
        sections = _section_samples(sections)
    vertices = []
    for y, width_scale, height_scale in sections:
        width, top = d.width * width_scale, d.belt * height_scale
        # Sculpted shoulders, door waist and tucked-under sill on modern cars.
        # Classic/SUV deliberately retain a straight folded-steel section.
        if rounded:
            section = [
                (-width * 0.82, -0.64),
                (width * 0.82, -0.64),
                (width * 0.94, -0.45),
                (width, -0.16),
                (width * 1.015, top * 0.28),
                (width * 1.01, top * 0.57),
                (width * 0.97, top * 0.82),
                (width * 0.90, top + 0.015),
                (width * 0.74, top + 0.12),
                (width * 0.42, top + 0.18),
                (0, top + 0.20),
                (-width * 0.42, top + 0.18),
                (-width * 0.74, top + 0.12),
                (-width * 0.90, top + 0.015),
                (-width * 0.97, top * 0.82),
                (-width * 1.01, top * 0.57),
                (-width * 1.015, top * 0.28),
                (-width, -0.16),
                (-width * 0.94, -0.45),
            ]
        else:
            section = [
                (-width * 0.90, -0.63),
                (width * 0.90, -0.63),
                (width, -0.35),
                (width, top * 0.55),
                (width * 0.96, top),
                (width * 0.74, top + 0.10),
                (0, top + (0.13 if upright else 0.17)),
                (-width * 0.74, top + 0.10),
                (-width * 0.96, top),
                (-width, top * 0.55),
                (-width, -0.35),
            ]
        # The end cap is also curved in plan; lamp/grille patches follow exactly
        # this curve. Keeping a flat cap would bury the outer headlight lenses.
        bend = 0.38 * max(0, (y - d.front + 1.2) / 1.2) if rounded else 0.04
        if rounded:
            section = _upper_profile(section)
        vertices.extend((x, y - bend * (x / 3.5) ** 2, z) for x, z in section)
    stride = 27 if rounded else 11
    rear_center = len(vertices)
    vertices.append((0, sections[0][0], sum(p[2] for p in vertices[:stride]) / stride))
    front_center = len(vertices)
    vertices.append(
        (
            0,
            sections[-1][0],
            sum(p[2] for p in vertices[(len(sections) - 1) * stride : len(sections) * stride])
            / stride,
        )
    )
    faces = [(rear_center, (i + 1) % stride, i) for i in range(stride)]
    for row in range(len(sections) - 1):
        for i in range(stride):
            faces.append(
                (
                    row * stride + i,
                    row * stride + (i + 1) % stride,
                    (row + 1) * stride + (i + 1) % stride,
                    (row + 1) * stride + i,
                )
            )
    last = (len(sections) - 1) * stride
    faces.extend((front_center, last + i, last + (i + 1) % stride) for i in range(stride))
    g.mesh(vertices, faces, "teal", True)
    obj = g.build(d.name + "Workpiece")
    # Remove the volume under the cabin so seats/feet can be seen through the glass.
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, (d.glass_back + d.glass_front) / 2, 1.8))
    cutter = bpy.context.object
    cutter.scale = (d.width * 1.65, d.glass_front - d.glass_back - 0.2, 4.0)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    cutter_materials(cutter, obj)
    mod = obj.modifiers.new("Hollow passenger compartment", "BOOLEAN")
    mod.operation, mod.object = "DIFFERENCE", cutter
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter, do_unlink=True)
    for y in (-4, 4):
        if d.style == "suv":
            cutter = square_arch_cutter(y)
        else:
            bpy.ops.mesh.primitive_cylinder_add(
                vertices=40,
                radius=1.71,
                depth=11,
                location=(0, y, -1.15),
                rotation=(0, math.pi / 2, 0),
            )
            cutter = bpy.context.object
        cutter_materials(cutter, obj)
        mod = obj.modifiers.new("Frozen hub wheel opening", "BOOLEAN")
        mod.operation, mod.object = "DIFFERENCE", cutter
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(cutter, do_unlink=True)
    if d.style == "sport":
        cutter = sport_intake_cutter(d)
        cutter_materials(cutter, obj)
        mod = obj.modifiers.new("Actual recessed oval intake", "BOOLEAN")
        mod.operation, mod.object = "DIFFERENCE", cutter
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(cutter, do_unlink=True)
    cut_lamp_pockets(obj, d)
    return bevel(obj, 0.045 if not upright else 0.06, 2, min_length=1.25)


def roof(g, d):
    width = d.width * (0.76 if d.style not in ("suv", "van") else 0.83)
    rear_width = width * (0.96 if d.style == "sport" else 1)
    sections = (
        (d.roof_back - 0.16, rear_width * 0.98, d.roof - 0.07),
        (d.roof_back + 0.2, rear_width, d.roof),
        ((d.roof_back + d.roof_front) / 2, width, d.roof + 0.035),
        (d.roof_front - 0.15, width * 0.99, d.roof),
        (d.roof_front + 0.10, width, d.roof - 0.06),
    )
    vertices = []
    qs = (-1, -0.92, -0.65, 0, 0.65, 0.92, 1)
    for thickness in (0, -0.14):
        for y, w, z in sections:
            for q in qs:
                vertices.append((w * q, y, z + 0.13 * (1 - q * q) + thickness))
    layer, stride = len(sections) * len(qs), len(qs)
    faces = []
    for i in range(len(sections) - 1):
        for j in range(len(qs) - 1):
            a = i * stride + j
            faces.extend(
                (
                    (a, a + 1, a + stride + 1, a + stride),
                    (layer + a, layer + a + stride, layer + a + stride + 1, layer + a + 1),
                )
            )
    for i in range(len(sections) - 1):
        for j in (0, stride - 1):
            a, b = i * stride + j, (i + 1) * stride + j
            faces.append((a, b, b + layer, a + layer))
    for i in (0, len(sections) - 1):
        for j in range(stride - 1):
            a = i * stride + j
            faces.append((a, a + layer, a + layer + 1, a + 1))
    g.mesh(vertices, faces, "teal", True)
    return width


def cabin(g, d):
    rw = roof(g, d)
    belt, side_x = d.belt + 0.10, d.width * 0.91
    lower_front = (side_x, d.glass_front, belt)
    upper_front = (rw * 0.99, d.roof_front, d.roof - 0.10)
    lower_back = (side_x, d.glass_back, belt)
    upper_back = (rw * 0.98, d.roof_back, d.roof - 0.10)
    modern = d.style not in ("classic", "suv", "van")
    curved_pane(
        g,
        [
            (-side_x, d.glass_front, belt),
            lower_front,
            upper_front,
            (-upper_front[0], upper_front[1], upper_front[2]),
        ],
        (0, 1, 0.2),
        0.16 if modern else 0.035,
    )
    curved_pane(
        g,
        [
            (-side_x, d.glass_back, belt),
            (-upper_back[0], upper_back[1], upper_back[2]),
            upper_back,
            lower_back,
        ],
        (0, -1, 0.2),
        0.12 if modern else 0.025,
        "teal" if d.style == "van" else "glass",
    )
    for side in (-1, 1):

        def mirror(p):
            return (side * p[0], p[1], p[2])

        for a, b in ((lower_front, upper_front), (upper_back, lower_back)):
            pillar(
                g,
                mirror(a),
                mirror(b),
                "teal",
                0.22 if d.style in ("classic", "suv") else 0.11,
                0.12 if not modern else 0.09,
            )
        line(g, [mirror(upper_front), mirror(upper_back)], 0.025 if modern else 0.065, "silver", 7)
        line(g, [mirror(lower_front), mirror(lower_back)], 0.027 if modern else 0.05, "dark", 6)
        span = d.glass_front - d.glass_back
        split = 0.50 if d.doors in (2, 3) else 0.46
        # Separate trapezoidal panes retain their proper A/B/C-pillar geometry.
        cuts = [0, split, 1]
        if d.style in ("wagon", "crossover", "suv", "van"):
            cuts = [0, 0.40, 0.72, 1]
        gap = 0.006 if modern else 0.018
        for left, right in zip(cuts, cuts[1:]):
            p0, p1 = interpolate(lower_front, lower_back, left + gap), interpolate(
                lower_front, lower_back, right - gap
            )
            p2, p3 = interpolate(upper_front, upper_back, right - gap), interpolate(
                upper_front, upper_back, left + gap
            )
            # A cargo van has stamped rear quarter panels, not passenger glass.
            material = "teal" if d.style == "van" and left >= 0.40 else "glass"
            curved_pane(
                g,
                [mirror(p0), mirror(p1), mirror(p2), mirror(p3)],
                (side, 0, 0.15),
                0.075 if modern else 0.02,
                material,
            )
        for fraction in cuts[1:-1]:
            pillar(
                g,
                mirror(interpolate(lower_front, lower_back, fraction)),
                mirror(interpolate(upper_front, upper_back, fraction)),
                "dark",
                0.11 if modern else 0.16,
                0.075 if modern else 0.10,
            )
        # Door seams remain on the shell, never wide black fake painted doors.
        seams = [d.glass_front - 0.35, d.glass_front - span * split, d.glass_back + 0.45]
        if d.doors == 2:
            seams = [d.glass_front - 0.40, d.glass_back + 1.05]
        for y in seams:
            line(
                g,
                [
                    (side * (d.width + 0.018), y, _seam_floor(y)),
                    (side * (d.width + 0.025), y, belt * 0.73),
                    (side * (side_x + 0.015), y, belt),
                ],
                0.017,
                "dark",
                5,
            )
        line(
            g,
            [(side * (d.width + 0.015), -2.1, -0.38), (side * (d.width + 0.015), 2.1, -0.38)],
            0.024,
            "dark",
            5,
        )
        handle_y = [d.glass_front - 1.15] if d.doors == 2 else [1.15, -2.05]
        for y in handle_y:
            g.box((side * (d.width + 0.035), y, belt * 0.63), (0.075, 0.58, 0.12), "silver")
        # Door-mounted mirrors have a short arm, body-colored cap and recessed face.
        line(
            g,
            [
                (side * side_x, d.glass_front - 0.65, belt + 0.12),
                (side * (d.width + 0.30), d.glass_front - 0.49, belt + 0.30),
            ],
            0.065,
            "dark",
            7,
        )
        soft_pad(
            g,
            (side * (d.width + 0.43), d.glass_front - 0.42, belt + 0.38),
            (0.48, 0.76, 0.40),
            "teal",
        )
        g.box(
            (side * (d.width + 0.43), d.glass_front - 0.81, belt + 0.38),
            (0.37, 0.025, 0.27),
            "silver",
        )
    # Wipers are modeled below the driver's sightline.
    for x in (-1.2, 1.1):
        line(
            g,
            [
                (x, d.glass_front + 0.018, belt + 0.04),
                (x + 0.50, d.glass_front - 0.40, belt + 0.47),
            ],
            0.025,
            "dark",
            5,
        )
    if d.style in ("wagon", "crossover", "suv"):
        for side in (-1, 1):
            line(
                g,
                [
                    (side * rw * 0.8, d.roof_back + 0.25, d.roof + 0.16),
                    (side * rw * 0.8, d.roof_back + 0.55, d.roof + 0.33),
                    (side * rw * 0.8, d.roof_front - 0.35, d.roof + 0.33),
                    (side * rw * 0.8, d.roof_front - 0.10, d.roof + 0.16),
                ],
                0.065,
                "dark",
                8,
            )


def soft_pad(g, center, size, material="rubber", rotate=0):
    """Four bevel rings produce rounded upholstery rather than a hard box."""
    x, y, z = center
    width, depth, height = size
    vertices = []
    for zz, inset in (
        (-height / 2, 0.10),
        (-height / 2 + 0.08, 0),
        (height / 2 - 0.08, 0),
        (height / 2, 0.10),
    ):
        outline = round_outline(0, 0, width - inset, depth - inset, min(width, depth) * 0.15, 3)
        for xx, yy in outline:
            vertices.append(
                (
                    x + xx,
                    y + yy * math.cos(rotate) - zz * math.sin(rotate),
                    z + yy * math.sin(rotate) + zz * math.cos(rotate),
                )
            )
    n = len(vertices) // 4
    faces = [tuple(reversed(range(n))), tuple(range(3 * n, 4 * n))]
    for row in range(3):
        for i in range(n):
            faces.append(
                (row * n + i, row * n + (i + 1) % n, (row + 1) * n + (i + 1) % n, (row + 1) * n + i)
            )
    g.mesh(vertices, faces, material, True)


def cabin_interior(g, d):
    g.box((0, -0.35, -0.26), (5.5, 6.7, 0.20), "dark")
    dash_y = min(2.45, d.glass_front - 0.6)
    soft_pad(g, (0, dash_y, 1.11), (5.65, 1.1, 0.60), "dark")
    g.box((0, 0.6, 0.42), (0.75, 3.4, 0.65), "dark")
    g.box((0, dash_y - 0.57, 1.32), (0.90, 0.035, 0.42), "glassLight")
    for x in (-1.25, 1.25):
        soft_pad(g, (x, -0.48, 0.48), (1.85, 2.15, 0.42))
        soft_pad(g, (x, -1.37, 1.30), (1.85, 0.43, 1.8), rotate=-0.12)
        soft_pad(g, (x, -1.49, 2.42), (0.86, 0.35, 0.48))
        for side in (-1, 1):
            soft_pad(g, (x + side * 0.76, -0.52, 0.64), (0.28, 1.65, 0.35))
        g.box((x + 0.93, -0.63, 0.86), (0.13, 0.20, 0.22), "red")
        for yy in (-0.95, -0.55, -0.15):
            g.box((x, yy, 0.701), (1.51, 0.035, 0.018), "dark")
    if d.style not in ("van", "sport"):
        soft_pad(g, (0, -3.18, 0.49), (5.6, 1.50, 0.48))
        soft_pad(g, (0, -3.82, 1.3), (5.6, 0.36, 1.6), rotate=-0.10)
    if d.style == "van":
        g.box((0, -2.0, 1.85), (6.4, 0.15, 4.2), "metal")
        for x in (-2.55, 2.55):
            line(g, [(x, -2.10, -0.15), (x, -6.45, -0.15)], 0.055, "silver", 7)
    # Existing hand IK uses this steering rim location: (-1.25,1.6,1.65).
    center = Vector((-1.25, 1.6, 1.65))
    for i in range(20):
        a, b = i * math.tau / 20, (i + 1) * math.tau / 20
        line(
            g,
            [
                tuple(
                    center + Vector((math.cos(a) * 0.64, math.sin(a) * 0.12, math.sin(a) * 0.54))
                ),
                tuple(
                    center + Vector((math.cos(b) * 0.64, math.sin(b) * 0.12, math.sin(b) * 0.54))
                ),
            ],
            0.055,
            "rubber",
            6,
        )
    for target in ((-0.62, 1.6, 1.65), (-1.88, 1.6, 1.65), (-1.25, 1.6, 1.13)):
        line(g, [tuple(center), target], 0.045, "dark", 6)
    # Instrument binnacle, three gauge faces, central display, air vents and gear lever.
    soft_pad(g, (-1.25, dash_y - 0.12, 1.60), (1.95, 0.80, 0.47), "dark")
    for x in (-1.70, -1.25, -0.80):
        g.tube((x, dash_y - 0.55, 1.62), (x, dash_y - 0.59, 1.62), 0.16, "silver", 12)
        line(g, [(x, dash_y - 0.62, 1.62), (x + 0.08, dash_y - 0.62, 1.70)], 0.014, "white", 4)
    g.box((0, dash_y - 0.60, 1.42), (1.0, 0.06, 0.64), "metal")
    g.box((0, dash_y - 0.64, 1.42), (0.82, 0.025, 0.45), "glassLight")
    for x in (-2.35, 1.65, 2.25):
        for z in (1.10, 1.18, 1.26):
            g.box((x, dash_y - 0.61, z), (0.40, 0.035, 0.025), "silver")
    line(g, [(0, 0.45, 0.80), (0, 0.60, 1.14)], 0.055, "silver", 8)
    g.tube((0, 0.60, 1.13), (0, 0.60, 1.23), 0.13, "dark", 12)
    for side in (-1, 1):
        g.box(
            (side * 3.22, -0.2, 0.90),
            (0.12, 3.4, 0.80),
            "wood" if d.style == "executive" else "dark",
        )
        line(g, [(side * 3.1, 0.4, 1.17), (side * 3.1, -0.45, 1.17)], 0.045, "silver", 7)


def face_patch(g, d, outline, material, offset=0.13, depth=0.045, surface=None):
    """A closed front panel follows the nose curvature instead of a flat banner."""
    curve = 0.04 if d.style in ("classic", "suv", "van") else 0.38
    base_y = d.front
    if surface is not None:
        # Conform each rigid housing as one assembly. Per-vertex projection onto
        # different bonnet/fender faces distorted the lens into separate shards.
        cx = (min(x for x, _ in outline) + max(x for x, _ in outline)) / 2
        cz = (min(z for _, z in outline) + max(z for _, z in outline)) / 2
        hit, _, _, _ = surface.ray_cast(Vector((cx, d.front + 8, cz)), Vector((0, -1, 0)), 32)
        if hit is not None:
            base_y = hit.y + curve * (cx / 3.5) ** 2
    points = [(x, base_y - curve * (x / 3.5) ** 2, z) for x, z in outline]
    depth = max(depth, offset + 0.015)
    vertices = [(x, y + offset - t, z) for t in (0, depth) for x, y, z in points]
    n = len(outline)
    cx = sum(x for x, _ in outline) / n
    cz = sum(z for _, z in outline) / n
    cy = base_y - curve * (cx / 3.5) ** 2
    vertices.extend(((cx, cy + offset, cz), (cx, cy + offset - depth, cz)))
    # A non-planar n-gon may triangulate across its curvature and sink behind the
    # bonnet. Explicit front/back fans retain the crown in every exported mesh.
    faces = [(i, (i + 1) % n, 2 * n) for i in range(n)]
    faces += [(i + n, 2 * n + 1, (i + 1) % n + n) for i in range(n)]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    g.mesh(vertices, faces, material)


def round_outline(x, z, width, height, radius=0.15, steps=4):
    radius = min(radius, width / 2, height / 2)
    result = []
    for cx, cz, start in (
        (x + width / 2 - radius, z + height / 2 - radius, 0),
        (x - width / 2 + radius, z + height / 2 - radius, math.pi / 2),
        (x - width / 2 + radius, z - height / 2 + radius, math.pi),
        (x + width / 2 - radius, z - height / 2 + radius, math.pi * 1.5),
    ):
        for i in range(steps + 1):
            a = start + i / steps * math.pi / 2
            result.append((cx + math.cos(a) * radius, cz + math.sin(a) * radius))
    return result


def nose_trim(g, d, surface):
    def patch(outline, material, offset=0.13, depth=0.045):
        face_patch(g, d, outline, material, offset, depth, surface)

    classic = d.style == "classic"
    square = d.style in ("suv", "van")
    center_z = 0.54 if d.style == "coupe" else d.belt * 0.54
    if d.style == "sport":
        # A genuine oval aperture, an annular edge, then recessed black backing.
        # A solid plate across the curved bonnet only looked like painted teeth.
        segments = 40
        vertices = []
        for offset in (0.08, -0.08):
            for width, height in ((2.42, 0.57), (2.28, 0.43)):
                for i in range(segments):
                    x = math.cos(i * math.tau / segments) * width
                    z = -0.06 + math.sin(i * math.tau / segments) * height
                    vertices.append((x, d.front + offset - 0.38 * (x / 3.5) ** 2, z))
        faces = []
        for i in range(segments):
            j = (i + 1) % segments
            faces.extend(
                (
                    (i, j, segments + j, segments + i),
                    (2 * segments + i, 3 * segments + i, 3 * segments + j, 2 * segments + j),
                    (i, 2 * segments + i, 2 * segments + j, j),
                    (segments + i, segments + j, 3 * segments + j, 3 * segments + i),
                )
            )
        g.mesh(vertices, faces, "dark", True)
        outline = [
            (
                math.cos(i * math.tau / segments) * 2.27,
                -0.06 + math.sin(i * math.tau / segments) * 0.42,
            )
            for i in range(segments)
        ]
        face_patch(g, d, outline, "dark", -0.28, 0.10)
        for x in (-1.8, -1.2, -0.6, 0, 0.6, 1.2, 1.8):
            face_patch(
                g,
                d,
                [(x - 0.025, -0.34), (x + 0.025, -0.34), (x + 0.025, 0.22), (x - 0.025, 0.22)],
                "metal",
                -0.13,
                0.10,
            )
    else:
        width = 2.8 if d.style == "executive" else 2.7 if classic else 2.5
        height = (
            0.50
            if d.style == "coupe"
            else 1.12 if d.style == "executive" else 0.84 if square else 0.70
        )
        patch(round_outline(0, center_z, width, height, 0.16), "silver", 0.15)
        patch(round_outline(0, center_z, width - 0.12, height - 0.12, 0.13), "dark", 0.19)
        if classic or d.style in ("executive", "suv"):
            for i in range(9):
                x = -width * 0.42 + width * 0.105 * i
                patch(
                    [
                        (x - 0.025, center_z - height * 0.38),
                        (x + 0.025, center_z - height * 0.38),
                        (x + 0.025, center_z + height * 0.38),
                        (x - 0.025, center_z + height * 0.38),
                    ],
                    "silver",
                    0.23,
                )
        else:
            for z in (-0.16, 0, 0.16):
                patch(round_outline(0, center_z + z, width - 0.23, 0.045, 0.02), "metal", 0.23)
    for side in (-1, 1):
        x = side * (
            2.4
            if d.style == "executive"
            else (
                2.05
                if d.style == "coupe"
                else 2.25 if d.style not in ("classic", "suv", "van") else 2.57
            )
        )
        if classic or d.style == "coupe":
            positions = [x] if classic else [x - 0.39, x + 0.39]
            for xx in positions:
                outline = [
                    (
                        xx + math.cos(i * math.tau / 24) * (0.32 if d.style == "coupe" else 0.46),
                        center_z
                        + math.sin(i * math.tau / 24) * (0.32 if d.style == "coupe" else 0.46),
                    )
                    for i in range(24)
                ]
                patch(outline, "silver", 0.15)
                outline = [
                    (
                        xx + math.cos(i * math.tau / 24) * (0.25 if d.style == "coupe" else 0.36),
                        center_z
                        + math.sin(i * math.tau / 24) * (0.25 if d.style == "coupe" else 0.36),
                    )
                    for i in range(24)
                ]
                patch(outline, "white", 0.22)
                patch(round_outline(xx, center_z - 0.05, 0.40, 0.07, 0.03), "lamp", 0.24)
        elif square:
            patch(round_outline(x, center_z + 0.02, 1.27, 0.86, 0.16), "dark", 0.14)
            patch(round_outline(x, center_z + 0.02, 1.02, 0.60, 0.10), "white", 0.21)
            patch(round_outline(x, center_z - 0.15, 0.90, 0.06, 0.025), "lamp", 0.25)
        elif d.style == "sport":
            # Entire lens lies on the low front cap, below the swept bonnet.
            # Keeping the outer point on the upper fender made a floating blade.
            shape = [
                (side * 1.58, 0.45),
                (side * 2.74, 0.55),
                (side * 2.68, 0.68),
                (side * 1.78, 0.61),
            ]
            patch(shape, "dark", 0.14)
            shape = [
                (side * 1.72, 0.49),
                (side * 2.60, 0.57),
                (side * 2.57, 0.625),
                (side * 1.86, 0.58),
            ]
            patch(shape, "white", 0.19)
            shape = [
                (side * 1.75, 0.50),
                (side * 2.57, 0.575),
                (side * 2.56, 0.608),
                (side * 1.79, 0.55),
            ]
            patch(shape, "lamp", 0.23)
        elif d.style == "crossover":
            patch(round_outline(x, center_z + 0.40, 1.35, 0.11, 0.05), "lamp", 0.15)
            patch(round_outline(x + side * 0.10, center_z - 0.25, 0.88, 0.57, 0.13), "dark", 0.14)
            patch(round_outline(x + side * 0.10, center_z - 0.25, 0.63, 0.33, 0.10), "white", 0.20)
        else:
            # An original tapered lens: three short dashes, no copied brand glyph.
            length = 1.50
            shape = [
                (x - side * length / 2, center_z - 0.19),
                (x + side * length / 2, center_z - 0.10),
                (x + side * length / 2, center_z + 0.36),
                (x - side * length / 2, center_z + 0.20),
            ]
            patch(_rounded_lens(shape), "dark", 0.14)
            shape = [
                (x - side * length * 0.40, center_z - 0.09),
                (x + side * length * 0.40, center_z - 0.01),
                (x + side * length * 0.40, center_z + 0.25),
                (x - side * length * 0.40, center_z + 0.13),
            ]
            patch(_rounded_lens(shape), "glassLight", 0.20)
            for i in (-1, 0, 1):
                patch(
                    round_outline(x + i * 0.37, center_z + 0.04, 0.22, 0.065, 0.025), "lamp", 0.23
                )
        # Corner air intakes, separately framed, replace the old solid bumper box.
        if not classic:
            patch(round_outline(side * 2.85, -0.24, 0.90, 0.42, 0.10), "dark", 0.13)
            for z in (-0.33, -0.22, -0.11):
                patch(round_outline(side * 2.85, z, 0.67, 0.035, 0.015), "metal", 0.18)
    lower = [
        (-d.width * 0.78, -0.52),
        (-d.width * 0.62, -0.68),
        (d.width * 0.62, -0.68),
        (d.width * 0.78, -0.52),
        (d.width * 0.72, -0.39),
        (-d.width * 0.72, -0.39),
    ]
    patch(lower, "silver" if d.style == "suv" else "dark", 0.13, 0.20)
    if classic:
        patch(round_outline(0, -0.17, 6.85, 0.22, 0.10), "silver", 0.29, 0.12)
    elif d.style == "suv":
        patch(round_outline(0, -0.10, 6.85, 0.40, 0.10), "dark", 0.30, 0.20)
        for x in (-1.75, 1.75):
            patch(round_outline(x, -0.19, 0.29, 0.35, 0.12), "silver", 0.42)
    else:
        patch(round_outline(0, -0.15, 3.75, 0.26, 0.10), "dark", 0.15)
    if d.style == "sport":
        face_patch(g, d, round_outline(0, 0.65, 1.65, 0.26, 0.035), "cream", 0.04)
    else:
        patch(
            round_outline(0, 0.16 if classic else -0.13, 1.65, 0.36, 0.035),
            "cream",
            0.05 if classic else 0.18,
        )


def _projected_hood_seam(g, d, side, surface):
    anchors = [
        (side * 2.22, d.glass_front + 0.2),
        (side * 1.87, d.front - 1.25),
        (side * 1.60, d.front - 0.58),
    ]
    points = []
    for a, b in zip(anchors, anchors[1:]):
        for i in range(4):
            t = i / 4
            x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            hit, normal, _, _ = surface.ray_cast(Vector((x, y, 8)), Vector((0, 0, -1)), 16)
            if hit is None:
                raise ValueError(d.name + " hood seam has no skin")
            points.append(tuple(hit + normal * 0.013))
    x, y = anchors[-1]
    hit, normal, _, _ = surface.ray_cast(Vector((x, y, 8)), Vector((0, 0, -1)), 16)
    if hit is None:
        raise ValueError(d.name + " hood seam tip has no skin")
    points.append(tuple(hit + normal * 0.013))
    line(g, points, 0.011, "dark", 5)


def body_character(g, d, surface):
    """Additional broad form cues, rather than multiplying tiny ornaments."""
    modern = d.style not in ("classic", "suv", "van")
    if modern:
        for side in (-1, 1):
            # A shoulder and lower scallop make door panels read as shaped metal.
            line(
                g,
                [
                    (side * d.width * 1.015, -2.1, d.belt * 0.80),
                    (side * d.width * 0.985, -0.5, d.belt * 0.76),
                    (side * d.width * 0.985, 1.7, d.belt * 0.78),
                ],
                0.023,
                "teal",
                6,
            )
            _projected_hood_seam(g, d, side, surface)
    if d.style == "crossover":
        for side in (-1, 1):
            g.box((side * d.width * 0.98, 0, -0.28), (0.17, 4.15, 0.55), "dark")
            g.box((side * d.width * 0.99, 0, -0.50), (0.19, 3.9, 0.10), "silver")
    if d.style == "suv":
        for side in (-1, 1):
            g.box((side * (d.width + 0.03), 0, -0.46), (0.23, 4.4, 0.23), "dark")
            g.box((side * 3.2, 4.50, d.belt + 0.10), (0.40, 1.4, 0.08), "teal")
            for y in (1.6, -1.7, -4.85):
                g.box(
                    (side * (d.width * 0.91 + 0.06), y, d.belt + 0.14), (0.07, 0.55, 0.12), "dark"
                )
    if d.style == "van":
        for side in (-1, 1):
            # Sloping but almost vertical cargo side: a stamped recessed field,
            # longitudinal sliding-door rail and wider vertical shut line.
            x = side * d.width * 0.865
            pts = [
                (x, -0.25, 2.28),
                (x, -5.8, 2.28),
                (x - side * 0.34, -5.8, 4.10),
                (x - side * 0.34, -0.25, 4.10),
            ]
            curved_pane(g, pts, (side, 0, 0), -0.055, "teal")
            line(g, pts + pts[:1], 0.026, "dark", 5)
            line(g, [(side * 3.69, 0.45, 2.1), (side * 3.69, -5.6, 2.1)], 0.045, "silver", 6)


def lighting_and_trim(g, d, surface):
    rear = d.rear - 0.035
    nose_trim(g, d, surface)
    body_character(g, d, surface)
    for side in (-1, 1):
        vertical = d.style in ("hatch", "wagon", "van", "suv")
        z = 0.70 if vertical else d.belt * 0.52
        g.box(
            (side * (3.03 if vertical else 2.55), rear, z),
            (0.45, 0.10, 1.35) if vertical else (1.75, 0.10, 0.47),
            "dark",
        )
        g.box(
            (side * (3.03 if vertical else 2.55), rear - 0.055, z),
            (0.32, 0.055, 1.13) if vertical else (1.55, 0.055, 0.31),
            "red",
        )
        g.box(
            (side * (3.03 if vertical else 2.55), rear - 0.09, z - 0.15),
            (0.23, 0.025, 0.16) if vertical else (0.50, 0.025, 0.10),
            "cream",
        )
        # Restrained body detail and lower structural sill, never giant paint rectangles.
        line(
            g,
            [(side * (d.width + 0.01), -2.0, -0.46), (side * (d.width + 0.01), 2.0, -0.46)],
            0.045,
            "dark" if d.style in ("suv", "crossover") else "silver",
            6,
        )
        g.box((side * (d.width + 0.025), -5.2, 0.7), (0.035, 0.62, 0.49), "dark")
        g.box((side * (d.width + 0.045), -5.2, 0.7), (0.035, 0.55, 0.42), "teal")
        for y in (-4, 4):
            if d.style == "suv":
                square_arch_lip(g, side, y, d.width)
            else:
                arch_lip(
                    g,
                    side,
                    y,
                    d.width * (1.025 if d.style not in ("classic", "van") else 1),
                    d.style == "crossover",
                )
    g.box((0, d.rear + 0.06, -0.28), (d.width * 1.77, 0.34, 0.28), "dark")
    g.box((0, rear - 0.10, -0.04), (1.9, 0.05, 0.43), "cream")
    g.tube((-2.46, rear + 0.35, -0.53), (-2.46, rear - 0.10, -0.53), 0.17, "silver", 12)
    g.tube((-2.46, rear - 0.11, -0.53), (-2.46, rear - 0.13, -0.53), 0.12, "dark", 12)
    if d.style == "sport":
        for side in (-1, 1):
            g.box((side * 2.15, d.rear + 0.48, 1.06), (0.15, 0.16, 0.40), "dark")
        g.box((0, d.rear + 0.49, 1.32), (5.2, 0.62, 0.13), "teal")
        for x in (-2.0, -1.3, 0, 1.3, 2.0):
            g.box((x, rear + 0.08, -0.47), (0.06, 0.6, 0.27), "dark")
        line(g, [(-2.7, rear - 0.10, 0.90), (2.7, rear - 0.10, 0.90)], 0.045, "red", 7)
    if d.style == "van":
        line(g, [(0, rear - 0.03, -0.20), (0, rear - 0.03, d.belt * 0.75)], 0.025, "dark", 5)
        line(
            g,
            [(0, d.glass_back - 0.035, d.belt + 0.10), (0, d.roof_back - 0.035, d.roof - 0.10)],
            0.025,
            "dark",
            5,
        )
        for side in (-1, 1):
            g.box((side * 0.30, d.glass_back - 0.07, d.belt + 0.56), (0.09, 0.09, 0.55), "silver")


def paint(obj):
    material = bpy.data.materials.get("vehiclePaint")
    if material is None:
        material = bpy.data.materials["teal"].copy()
        material.name = "vehiclePaint"
        material["tint_group"] = "VehiclePaint"
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 0.28
    shader.inputs["Metallic"].default_value = 0.32
    shader.inputs["Coat Weight"].default_value = 0.24
    for i, source in enumerate(list(obj.data.materials)):
        if source and source.name == "teal":
            obj.data.materials[i] = material
    return obj


def _seam_floor(y):
    floor = -0.35
    for axle in (-4, 4):
        distance = abs(y - axle)
        if distance < 1.74:
            floor = max(floor, -1.15 + math.sqrt(1.74**2 - distance**2))
    return floor


def _triangulate_warped_hard_faces(obj):
    """Resolve nonplanar hard n-gons with no vertex or silhouette changes."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    warped = []
    for face in bm.faces:
        if face.smooth or len(face.verts) <= 3:
            continue
        points = [tuple(v.co) for v in face.verts]
        normal = [0.0, 0.0, 0.0]
        for a, b in zip(points, points[1:] + points[:1]):
            normal[0] += (a[1] - b[1]) * (a[2] + b[2])
            normal[1] += (a[2] - b[2]) * (a[0] + b[0])
            normal[2] += (a[0] - b[0]) * (a[1] + b[1])
        length = math.sqrt(sum(v * v for v in normal))
        if length < 1e-12:
            continue
        normal = [v / length for v in normal]
        origin = points[0]
        distance = max(abs(sum((p[k] - origin[k]) * normal[k] for k in range(3))) for p in points)
        if distance > 0.0001:
            warped.append(face)
    bmesh.ops.triangulate(bm, faces=warped, quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def vehicle(Geometry, d):
    body = shell(Geometry, d)
    surface = BVHTree.FromPolygons(
        [v.co.copy() for v in body.data.vertices], [tuple(p.vertices) for p in body.data.polygons]
    )
    g = Geometry()
    cabin(g, d)
    cabin_interior(g, d)
    lighting_and_trim(g, d, surface)
    mesh = body.data
    first = len(g.faces)
    g.mesh([tuple(v.co) for v in mesh.vertices], [tuple(p.vertices) for p in mesh.polygons], "teal")
    for i, poly in enumerate(mesh.polygons):
        g.materials[first + i] = mesh.materials[poly.material_index].name
        g.smooth[first + i] = poly.use_smooth
    bpy.data.objects.remove(body, do_unlink=True)
    obj = paint(g.build(d.name))
    _triangulate_warped_hard_faces(obj)
    obj["ProductionVehicleStyle"] = d.style
    obj["AcceptedHubCoordinates"] = "x=+/-3.6 y=+/-4 z=-1.15 radius=1.5"
    obj["ArtOnly"] = True
    obj.data.calc_loop_triangles()
    if len(obj.data.loop_triangles) > 10000:
        raise ValueError(d.name + " exceeds the10k body triangle budget")
    return obj


def build(Geometry):
    """Return ten independently shaped, editable bodies; unchanged wheels are shared."""
    return [vehicle(Geometry, design) for design in DESIGNS]
