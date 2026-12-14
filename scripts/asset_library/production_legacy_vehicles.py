"""Goal8 original shared wheel and legacy sedan visual compatibility.

Blender +Y forward, +Z up. Wheel axle is +X, radius1.5; accepted chassis,
wheel centres, mass, collisions and driving coefficients are never changed here.
The legacy sedan intentionally shares the authored VolnaClassic family; it is
not an eleventh catalog vehicle. All geometry is authored in this repository.
"""

import math
from dataclasses import replace

from asset_library.production_vehicles import DESIGNS, vehicle


def _lathe(g, profile, segments, material):
    """Closed X/radius cross-section, including the inner tyre/rim belt."""
    vertices = [
        (x, math.cos(i * math.tau / segments) * r, math.sin(i * math.tau / segments) * r)
        for x, r in profile
        for i in range(segments)
    ]
    faces = []
    for row in range(len(profile)):
        next_row = (row + 1) % len(profile)
        for i in range(segments):
            j = (i + 1) % segments
            faces.append(
                (
                    row * segments + i,
                    row * segments + j,
                    next_row * segments + j,
                    next_row * segments + i,
                )
            )
    g.mesh(vertices, faces, material, True)


def _spoke(g, side, angle):
    # Four genuinely flat faces define a tapered, slightly swept alloy blade.
    # Both faces of the wheel are visible on open wheel arches; neither is a cap.
    points = []
    for radius, tangent in ((0.22, -0.13), (0.98, -0.08), (0.98, 0.12), (0.22, 0.13)):
        points.append(
            (
                math.cos(angle) * radius - math.sin(angle) * tangent,
                math.sin(angle) * radius + math.cos(angle) * tangent,
            )
        )
    vertices = [(side * x, y, z) for x in (0.31, 0.39) for y, z in points]
    g.mesh(
        vertices,
        [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)],
        "silver",
    )


def shared_wheel(Geometry):
    g = Geometry()
    # True circumferential tread grooves; no disconnected tread strips, logos,
    # or intersecting decorative tyres. The inner belt closes the original hole.
    profile = [
        (-0.40, 1.02),
        (-0.385, 1.30),
        (-0.24, 1.47),
        (-0.14, 1.50),
        (-0.12, 1.465),
        (-0.08, 1.465),
        (-0.06, 1.50),
        (0.06, 1.50),
        (0.08, 1.465),
        (0.12, 1.465),
        (0.14, 1.50),
        (0.24, 1.47),
        (0.385, 1.30),
        (0.40, 1.02),
    ]
    _lathe(g, profile, 32, "rubber")
    for side in (-1, 1):
        _lathe(
            g,
            [(side * 0.34, 1.05), (side * 0.42, 1.05), (side * 0.42, 0.90), (side * 0.34, 0.90)],
            32,
            "silver",
        )
        for i in range(5):
            _spoke(g, side, i * math.tau / 5 + math.pi / 2)
        g.tube((side * 0.38, 0, 0), (side * 0.45, 0, 0), 0.27, "silver", 8)
    # A restrained dark brake rotor reads behind genuine gaps between spokes.
    g.tube((-0.25, 0, 0), (-0.18, 0, 0), 0.84, "metal", 20)
    g.tube((-0.30, 0, 0), (0.30, 0, 0), 0.19, "dark", 8)
    obj = g.build("CarWheel")
    obj.data.calc_loop_triangles()
    if len(obj.data.loop_triangles) > 1700:
        raise ValueError("Shared wheel exceeds its1700 triangle budget")
    for vertex in obj.data.vertices:
        if abs(vertex.co.x) > 0.451 or math.hypot(vertex.co.y, vertex.co.z) > 1.501:
            raise ValueError("Shared wheel violates the accepted visual envelope")
    return obj


def build(Geometry):
    """Two replacement assets only; existing catalog and moped stay separate."""
    return [vehicle(Geometry, replace(DESIGNS[0], name="VolnaBody")), shared_wheel(Geometry)]


def build_vehicles(Geometry):
    """Drop-in alias for production_small_vehicles.build_vehicles."""
    from asset_library.production_small_vehicles import build_moped

    return build(Geometry) + build_moped(Geometry)
