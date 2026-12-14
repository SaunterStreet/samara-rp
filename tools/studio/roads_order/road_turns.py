"""Round hand-built bus intersections using the swept body of a 31-stud vehicle."""

import math
from functools import lru_cache

import numpy as np
from shapely import (
    constrained_delaunay_triangles,
    contains_xy,
    points,
    prepare,
    union_all,
)
from shapely.geometry import LineString, Polygon


def pavement(triangles):
    solid = union_all([Polygon(t) for t in triangles], grid_size=0.002).buffer(0.07)
    prepare(solid)
    return solid


def surveyed_extensions(area, streets, lines):
    # CI has only the centre lines and nominal cross sections. Export the actual
    # widened junction pavement wherever a scheduled path approaches it.
    nominal = union_all(
        [
            LineString(row["points"]).buffer(
                streets["profiles"][row["profile"]][0] / 2 + 1.3
            )
            for row in streets["streets"]
            if row["profile"] not in ("WALK", "YD", "YD2")
        ]
    )
    nearby = union_all(
        [
            LineString(row["points"]).buffer(8)
            for row in lines.values()
            if row["kind"] != "Tram"
        ]
    )
    extra = area.difference(nominal).intersection(nearby).simplify(0.04)
    return [
        [[round(x, 3), round(z, 3)] for x, z in list(t.exterior.coords)[:3]]
        for t in constrained_delaunay_triangles(extra).geoms
        if t.area > 0.005
    ]


def cubic(a, b, c, d, n=7):
    t = np.linspace(0, 1, n + 1)[:, None]
    return (
        (1 - t) ** 3 * a + 3 * (1 - t) ** 2 * t * b + 3 * (1 - t) * t * t * c + t**3 * d
    )


def normal(v):
    return np.array([-v[1], v[0]])


def cross(v, w):
    return v[0] * w[1] - v[1] * w[0]


def minimum_radius(points):
    u = points[1:-1] - points[:-2]
    v = points[2:] - points[1:-1]
    twice = np.abs(u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0])
    mask = twice > 0.0001
    if not mask.any():
        return math.inf
    return np.min(
        np.linalg.norm(u[mask], axis=1)
        * np.linalg.norm(v[mask], axis=1)
        * np.linalg.norm((u + v)[mask], axis=1)
        / (2 * twice[mask])
    )


def road_joins(area, platforms):
    stops = np.asarray(platforms)

    def approach_limit(end, u, limit):
        offsets = stops - end
        side = np.abs(offsets @ normal(u))
        along = offsets @ u
        distances = along[(side < 0.7) & (along > 2) & (along <= limit + 1)]
        return min(limit, float(distances.min()) - 1) if len(distances) else limit

    @lru_cache(maxsize=None)
    def rounded(a, b, c, d, width0, width1):
        a, b, c, d = map(lambda item: np.asarray(item, dtype=float), (a, b, c, d))
        u = (b - a) / np.linalg.norm(b - a)
        v = (d - c) / np.linalg.norm(d - c)
        sin = cross(u, v)
        angle = math.atan2(sin, u @ v)
        if abs(angle) < math.radians(20):
            return None
        left, right = normal(u), normal(v)
        length0 = approach_limit(b, -u, min(155, 0.44 * np.linalg.norm(b - a)))
        length1 = approach_limit(c, v, min(155, 0.44 * np.linalg.norm(d - c)))
        start = b - u * length0
        end = c + v * length1

        def offsets(width):
            # On a two-lane street keep the wheels on the right side of the centre line.
            inward = width / 2 - 5.7 - 4.3
            return [s for s in (0, -1, -3, -6, -9, -11, -12, 1, 3, 6) if s >= -inward]

        shifts = sorted(
            ((j, k) for j in offsets(width0) for k in offsets(width1)),
            key=lambda s: abs(s[0]) + abs(s[1]),
        )
        # Clockwise and counterclockwise turns share the same geometric solver.
        # Taper back to each lane before the next platform or intersection.
        best = None
        for radius in (42, 38, 35, 32):
            trim = radius * math.tan(abs(angle) * 0.5)
            angles = np.linspace(
                0, angle, max(6, math.ceil(abs(angle) * radius / 3)) + 1
            )
            ca, sa = np.cos(angles), np.sin(angles)
            for s0, s1 in shifts:
                q0, q1 = b + left * s0, c + right * s1
                corner = q0 + u * cross(q1 - q0, v) / sin
                start_arc = corner - u * trim
                end_arc = corner + v * trim
                l0 = (start_arc - start) @ u
                l1 = (end - end_arc) @ v
                if min(l0, l1) < 5:
                    continue
                center = start_arc + math.copysign(radius, sin) * left
                r = start_arc - center
                arc = center + np.column_stack(
                    (r[0] * ca - r[1] * sa, r[0] * sa + r[1] * ca)
                )
                before = cubic(
                    start,
                    start + u * l0 / 3,
                    start_arc - u * l0 / 3,
                    start_arc,
                    max(3, math.ceil(l0 / 7)),
                )
                after = cubic(
                    end_arc,
                    end_arc + v * l1 / 3,
                    end - v * l1 / 3,
                    end,
                    max(3, math.ceil(l1 / 7)),
                )
                path = np.concatenate([before, arc[1:], after[1:]])
                rmin = minimum_radius(path)
                if rmin < 31.5:
                    continue
                dirs = np.gradient(path, axis=0)
                dirs /= np.linalg.norm(dirs, axis=1)[:, None]
                normals = np.column_stack((-dirs[:, 1], dirs[:, 0]))
                # Wheels and the corners of a long coach must stay on surveyed asphalt.
                sweep = np.concatenate(
                    [
                        path + i * dirs + j * normals
                        for i, j in (
                            (-10, -4.6),
                            (-10, 4.6),
                            (10, -4.6),
                            (10, 4.6),
                            (-15, -4.2),
                            (-15, 4.2),
                            (15, -4.2),
                            (15, 4.2),
                        )
                    ]
                )
                legal = contains_xy(area, sweep[:, 0], sweep[:, 1])
                if legal.all():
                    return path.tolist()
                # At a tight two-lane junction a coach may need a curved curb apron.
                # Minimise the wheel envelope beyond the existing pavement before the body.
                # The separately baked curb geometry is checked against the delivered route.
                wheels = float(legal[: 4 * len(path)].mean())
                score = (wheels, float(legal.mean()), rmin)
                if best is None or score > best[0]:
                    best = (score, path)
        return None if best is None else best[1].tolist()

    return rounded


def check_wheel_support(triangles, routes):
    """Check each physical axle every two studs against the baked surface triangles."""
    raw = union_all([Polygon(t) for t in triangles], grid_size=0.002)
    prepare(raw)
    counts = {}
    for key, line in routes.items():
        kind = line["kind"]
        if kind == "Tram":
            continue
        path = LineString(line["points"])
        samples = np.linspace(0, path.length, math.ceil(path.length / 2) + 1)
        centers = np.asarray([path.interpolate(s).coords[0] for s in samples])
        tangents = np.gradient(centers, axis=0)
        tangents /= np.linalg.norm(tangents, axis=1)[:, None]
        normals = np.column_stack((-tangents[:, 1], tangents[:, 0]))
        # Half wheelbase and half track from ServiceVehicleConfig.heavy.
        half_length, half_width = (4, 3.6) if kind == "Minibus" else (10, 4.6)
        probes = np.concatenate(
            [
                centers + x * tangents + z * normals
                for x in (-half_length, half_length)
                for z in (-half_width, half_width)
            ]
        )
        indices = np.flatnonzero(~contains_xy(raw, probes[:, 0], probes[:, 1]))
        edge = probes[indices]
        max_gap = max((raw.distance(p) for p in points(edge)), default=0.0)
        # A centre probe on a seam and a wheel fully on the kerb are distinct.
        # Use the true 1.2-stud projected tread width if the centre misses.
        for index in indices:
            tread = 0.6 * normals[index % len(normals)]
            strip = LineString([probes[index] - tread, probes[index] + tread])
            assert raw.intersects(strip), (
                key,
                "unsupported tyre",
                probes[index].tolist(),
            )
        counts[key] = (len(probes), len(edge), round(max_gap, 4))
    return counts
