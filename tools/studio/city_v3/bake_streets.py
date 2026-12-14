"""Запечь геометрию для Streets.install и маршруты для Services.apply.

Из корня проекта под Python 3.10+:
    python -m pip install shapely==2.1.2
    python tools/studio/city_v3/bake_streets.py
    python -m unittest discover -s tools/studio/city_v3 -p test_streets.py

Вход — network.json и districts.json. Выход — build/city_v3/{streets,routes}.json.
"""

import argparse
import json
from collections import Counter
from math import acos, atan2, ceil, cos, degrees, floor, hypot, pi, tan
from pathlib import Path

import shapely
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import substring

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]


def street_curve(points, shared):
    """Keep named junctions exact; round the approaches and intermediate bends."""
    result = [points[0]]
    for a, b, c in zip(points, points[1:], points[2:]):
        u, v = unit(a, b), unit(b, c)
        trim = min(42, distance(a, b) * 0.22, distance(b, c) * 0.22)
        if tuple(b) in shared or abs(u[0] * v[1] - u[1] * v[0]) < 0.025:
            result.append(b)
            continue
        p, q = move(b, u, -trim), move(b, v, trim)
        for i in range(5):
            t = i / 4
            result.append(
                [
                    (1 - t) ** 2 * p[k] + 2 * (1 - t) * t * b[k] + t * t * q[k]
                    for k in (0, 1)
                ]
            )
    result.append(points[-1])
    return LineString(result).simplify(0.3)


def xy(a):
    return [round(float(v), 3) for v in a]


def unit(a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    k = hypot(dx, dz)
    return dx / k, dz / k


def distance(a, b):
    return hypot(b[0] - a[0], b[1] - a[1])


def move(p, d, n):
    return [p[0] + d[0] * n, p[1] + d[1] * n]


def frame(line, s):
    p = line.interpolate(s).coords[0]
    u = unit(
        line.interpolate(max(0, s - 0.5)).coords[0],
        line.interpolate(min(line.length, s + 0.5)).coords[0],
    )
    return p, u, (-u[1], u[0])


def join(values):
    return shapely.union_all(values, grid_size=0.001)


def ribbon(line, w):
    return line.buffer(w / 2, cap_style="flat", join_style="mitre", mitre_limit=2)


def leg(street, a, b):
    return substring(street, street.project(Point(a)), street.project(Point(b)))


# Coordinates refer to junctions surveyed in network.json. A blank station is
# an access leg from the actual dispatch office, without a boarding platform.
B, C, D, E = (1670, 115), (1832, 685), (245, 523), (155, 116)
P, Q, R, S = (646, 165), (638, 380), (1160, 357), (1120, 80)
V, W, X, Y = (-1550, 622), (-1455, 1425), (-520, 1328), (-404, 564)
J = (1760, -438)
FOUNDRY_NORTH, WORKSHOPS_NORTH, EAST_YARD = (1790, -684), (2432, -684), (2385, -340)
DEPOT_RETURN = [
    ("Foundry", J, FOUNDRY_NORTH, None),
    ("TramAvenue", FOUNDRY_NORTH, WORKSHOPS_NORTH, None),
    ("Workshops", WORKSHOPS_NORTH, EAST_YARD, None),
    ("WorksYard", EAST_YARD, "depot", None),
]
LINES = {
    "Bus": [
        ("Workshops", "depot", (2200, 700), "Восточный парк"),
        ("GardenRing", (2200, 700), D, "Садовое кольцо"),
        ("Merchant", D, E, None),
        ("StationLink", E, (2160, 80), "Деловой квартал"),
        ("Workshops", (2160, 80), EAST_YARD, "Диспетчерская"),
        ("WorksYard", EAST_YARD, J, None),
        ("Foundry", J, FOUNDRY_NORTH, None),
        ("TramAvenue", FOUNDRY_NORTH, WORKSHOPS_NORTH, None),
        ("Workshops", WORKSHOPS_NORTH, "depot", None),
    ],
    "Trolley": [
        ("WorksYard", "depot", J, None),
        ("Foundry", J, B, "Литейная слобода"),
        ("StationLink", B, P, "Связистов"),
        ("Council", P, Q, None),
        ("Theatre", Q, R, "Театральный сквер"),
        ("Exchange", R, S, None),
        ("StationLink", S, B, None),
        ("Foundry", B, J, None),
        *DEPOT_RETURN,
    ],
    "Minibus": [
        ("WorksYard", "depot", J, None),
        ("Foundry", J, C, "Заводская"),
        ("GardenRing", C, V, "Автостанция"),
        ("Dacha", V, W, "Дачный переулок"),
        ("SouthBank", W, X, "Южные сады"),
        ("SchoolStreet", X, Y, "Автошкола"),
        ("GardenRing", Y, C, "Восточные кварталы"),
        ("Foundry", C, J, None),
        *DEPOT_RETURN,
    ],
}


# The 20-stud bus wheelbase and speed-dependent steering require a wide arc at
# the depot junctions and the turn across the market. At Merchant, 47 studs
# preserves the full five-stud pavement in front of the existing corner house.
TURN_RADII = {
    ("Workshops", "GardenRing"): 52,
    ("Merchant", "StationLink"): 47,
    ("Foundry", "TramAvenue"): 52,
    ("TramAvenue", "Workshops"): 52,
}


def stitch_lanes(legs, radii):
    """Trim both offset lanes before making a single tangent turn through the junction."""
    curves = []
    starts = [0 for _ in legs]
    ends = [p.length for p in legs]
    for i, incoming in enumerate(legs):
        j = (i + 1) % len(legs)
        outgoing = legs[j]
        _, u, _ = frame(incoming, incoming.length)
        _, v, _ = frame(outgoing, 0)
        if u[0] * v[0] + u[1] * v[1] > 0.995:
            curves.append([])
            continue
        trim = min(43, incoming.length * 0.24, outgoing.length * 0.24)
        radius = radii[i]
        trim_in = trim_out = trim
        handle = 0.56
        if radius is not None:
            # Intersect the two offset lane tangents. Their centre points end
            # at different distances from the intersection of the lane axes.
            p, q = incoming.coords[-1], outgoing.coords[0]
            dx, dz = q[0] - p[0], q[1] - p[1]
            cross = u[0] * v[1] - u[1] * v[0]
            angle = acos(max(-1, min(1, u[0] * v[0] + u[1] * v[1])))
            tangent_length = radius * tan(angle / 2)
            trim_in = tangent_length - (dx * v[1] - dz * v[0]) / cross
            trim_out = tangent_length + (dx * u[1] - dz * u[0]) / cross
            if not (0 < trim_in < incoming.length and 0 < trim_out < outgoing.length):
                raise ValueError(
                    f"Turning radius {radius} exceeds junction approaches {p}, {q}"
                )
            # Cubic representation of the tangent circle arc.
            handle = 4 / 3 * tan(angle / 4) / tan(angle / 2)
        ends[i] -= trim_in
        starts[j] += trim_out
        a, u, _ = frame(incoming, ends[i])
        b, v, _ = frame(outgoing, starts[j])
        cross = u[0] * v[1] - u[1] * v[0]
        if abs(cross) < 0.01:
            raise ValueError(f"Depot route requires a through street: {a} to {b}")
        dx, dz = b[0] - a[0], b[1] - a[1]
        before = (dx * v[1] - dz * v[0]) / cross
        after = (u[0] * dz - u[1] * dx) / cross
        if min(before, after) < 0:
            raise ValueError(f"Junction tangents do not meet forward: {a} to {b}")
        c = move(a, u, before * handle)
        d = move(b, v, -after * handle)
        samples = []
        for z in range(1, 10):
            t = z / 10
            samples.append(
                [
                    (1 - t) ** 3 * a[k]
                    + 3 * t * (1 - t) ** 2 * c[k]
                    + 3 * t * t * (1 - t) * d[k]
                    + t**3 * b[k]
                    for k in (0, 1)
                ]
            )
        curves.append(samples)
    turns = []
    points = []
    for i, leg_line in enumerate(legs):
        if starts[i] >= ends[i]:
            raise ValueError(f"Adjacent turns overlap on route leg {i + 1}")
        points.extend(substring(leg_line, starts[i], ends[i]).coords)
        points.extend(curves[i])
        if curves[i]:
            following = (i + 1) % len(legs)
            corner = [
                leg_line.interpolate(ends[i]).coords[0],
                *curves[i],
                legs[following].interpolate(starts[following]).coords[0],
            ]
            turns.append(LineString(corner))
    clean = [points[0]]
    for p in points[1:]:
        if distance(clean[-1], p) > 0.65:
            clean.append(p)
    if distance(clean[-1], clean[0]) < 0.65:
        clean.pop()
    return LineString([*clean, clean[0]]).simplify(0.12), turns


def swept_width(line, length, width):
    footprints = []
    n = ceil(line.length / 4)
    for k in range(n + 1):
        p, u, right = frame(line, k * line.length / n)
        front, rear = move(p, u, length / 2), move(p, u, -length / 2)
        footprints.append(
            Polygon(
                [
                    move(front, right, width / 2),
                    move(front, right, -width / 2),
                    move(rear, right, -width / 2),
                    move(rear, right, width / 2),
                ]
            )
        )
    return join(
        [a.union(b).convex_hull for a, b in zip(footprints, footprints[1:])]
    ).simplify(0.16, preserve_topology=True)


def bake_routes(spec, roads, intersections, districts):
    routes, bays, wire, shelters = {}, [], [], []
    obstructions = [
        Polygon(o["corners"])
        for d in districts["districts"]
        for o in d["objects"]
        if "corners" in o
    ]
    obstructions.extend(
        Point(o["at"]).buffer(29)
        for d in districts["districts"]
        for o in d["objects"]
        if o["name"] == "@Apron"
    )
    for route, legs in LINES.items():
        drive, wire_paths, stops = [], [], []
        depot = districts["spec"]["sites"][route][:2]
        for name, a, b, label in legs:
            line, profile, width, side = roads[name]
            path = leg(line, depot if a == "depot" else a, depot if b == "depot" else b)
            mid, depth = -1000, 0
            dists = {0.0, path.length}
            if label:
                mid = path.length * 0.51
                if label == "Диспетчерская":
                    mid = leg(line, a, depot).length * 0.51
                # A straight bay must clear intersections, buildings, and other
                # boarding islands placed earlier in the same city.
                candidates = sorted(
                    range(55, int(path.length) - 55, 4), key=lambda s: abs(s - mid)
                )
                for s in candidates:
                    p, u, n = frame(path, s)
                    pa, pb = path.interpolate(s - 46), path.interpolate(s + 46)
                    if pa.distance(pb) < 91.99999 or any(
                        Point(p).distance(q) < 85 for q in intersections
                    ):
                        continue
                    end = Point(move(p, n, width / 2 + 20))
                    if any(end.distance(poly) < 18 for poly in obstructions) or any(
                        end.distance(Point(stop[:2])) < 65 for stop in shelters
                    ):
                        continue
                    mid = s
                    break
                else:
                    raise ValueError(f"No straight bay on {route}/{name}")
                p, u, n = frame(path, mid)

                def local(x, z):
                    return move(move(p, u, x), n, z)

                depth = 12
                shape = Polygon(
                    [
                        local(-55, width / 2 - 0.5),
                        local(-29, width / 2 + depth),
                        local(29, width / 2 + depth),
                        local(55, width / 2 - 0.5),
                    ]
                )
                bays.append((shape, side or 5))
                stops.append(
                    dict(label=label, position=xy(local(0, width / 2 + depth + 2)))
                )
                shelters.append([*xy(local(0, width / 2 + depth + 7)), *xy(n)])
                dists.update(mid + shift for shift in range(-60, 61, 6))
            dists.update(path.project(Point(v)) for v in path.coords)
            pts = []
            for s in sorted(dists):
                here, t, right = frame(path, s)
                ramp = max(0, min(1, (60 - abs(mid - s)) / 38))
                pull = (1 - cos(ramp * pi)) / 2
                offset = width / 2 - 6.5 + max(0, depth - 1.04) * pull
                point = move(here, right, offset)
                if not pts or distance(pts[-1], point) > 0.12:
                    pts.append(point)
            drive.append(LineString(pts))
            if route == "Trolley":
                wires = []
                for i in range(ceil(path.length / 66) + 1):
                    loc, t, right = frame(
                        path, i * path.length / ceil(path.length / 66)
                    )
                    wires.append(
                        [
                            *xy(move(loc, right, width / 2 - 5.5)),
                            *xy(move(loc, right, width / 2 + side - 1)),
                        ]
                    )
                wire_paths.extend(wires)
        radii = [
            TURN_RADII.get((part[0], legs[(i + 1) % len(legs)][0]))
            for i, part in enumerate(legs)
        ]
        line, turns = stitch_lanes(drive, radii)
        for corner in turns:
            surface = swept_width(
                corner,
                31 if route != "Minibus" else 15.1,
                11.4 if route != "Minibus" else 9.4,
            )
            bays.append((surface, 5))
        # Spawn on the route, facing its first stop. Game orientation is local -Z.
        along = 12
        near, u, n = frame(line, along)
        parking = [*xy(near), round(degrees(atan2(-u[0], -u[1])), 3)]
        routes[route] = {
            "points": [xy(p) for p in line.coords],
            "stops": stops,
            "parking": parking,
        }
        if wire_paths:
            wire = wire_paths + [wire_paths[0]]
    tram = spec["tram"]
    z = tram["z"]
    stops = [
        dict(label=label, position=[x, z - 15]) for x, label in reversed(tram["stops"])
    ]
    routes["Tram"] = {
        "points": [[tram["east"] - 8, z - 7], [tram["west"] + 8, z - 7]],
        "stops": stops,
        "parking": [tram["stops"][-1][0] + 38, z - 7, 90],
    }
    yard = spec["drivingYard"]
    routes["School"] = {
        "points": yard["points"],
        "parking": yard["parking"],
        "stops": [],
    }
    return routes, bays, wire, shelters


def components(g):
    if g.geom_type in (
        "MultiPolygon",
        "GeometryCollection",
        "MultiLineString",
        "MultiPoint",
    ):
        for child in g.geoms:
            yield from components(child)
    elif not g.is_empty:
        yield g


def plates(geometry):
    """Constrained triangles preserve holes and concave corners. Cell boundaries
    keep the collision/map culling bounds local, including kilometer-long streets."""
    result = []
    xmin, zmin, xmax, zmax = geometry.bounds
    for x in range(floor(xmin / 256), ceil(xmax / 256)):
        for z in range(floor(zmin / 256), ceil(zmax / 256)):
            cell = box(x * 256, z * 256, (x + 1) * 256, (z + 1) * 256)
            patch = geometry.intersection(cell)
            for poly in components(patch):
                if poly.geom_type != "Polygon" or poly.area < 0.001:
                    continue
                vertices = list(poly.exterior.coords)[:-1]
                if (
                    len(vertices) == 4
                    and not poly.interiors
                    and abs(
                        distance(vertices[0], vertices[2])
                        - distance(vertices[1], vertices[3])
                    )
                    < 0.001
                    and abs(
                        distance(vertices[0], vertices[1])
                        - distance(vertices[2], vertices[3])
                    )
                    < 0.001
                    and abs(
                        distance(vertices[1], vertices[2])
                        - distance(vertices[3], vertices[0])
                    )
                    < 0.001
                ):
                    result.append([xy(a) for a in vertices])
                    continue
                triangles = shapely.constrained_delaunay_triangles(poly)
                assert abs(sum(t.area for t in triangles.geoms) - poly.area) < 0.01
                for tri in triangles.geoms:
                    if tri.area >= 0.001:
                        result.append([xy(a) for a in list(tri.exterior.coords)[:3]])
    return result


def bake(spec, districts):
    counts = Counter(tuple(p) for s in spec["streets"] for p in s["points"])
    shared = {p for p, n in counts.items() if n > 1}
    flat, walks, footways, roads = {}, [], [], {}
    junctions = [Point(p) for p in shared]
    maps = []
    lane_marks = []
    zebras = []
    rail_cross = []
    bridge = "RiversideHighway"
    for row in spec["streets"]:
        name, profile = row["id"], row["profile"]
        width, side = spec["profiles"][profile]
        line = street_curve(row["points"], shared)
        roads[name] = (line, profile, width, side)
        for a, b in zip(line.coords, list(line.coords)[1:]):
            maps.append([*xy(a), *xy(b), width, profile == "WALK"])
        if name == bridge:
            # The first section merges level with the promenade intersection.
            far_ramp = LineString([[1026, -2470], row["points"][-1]])
            flat["BridgeNorth"] = ribbon(far_ramp, width)
            walks.append(ribbon(far_ramp, width + 11))
            line = LineString([row["points"][0], [1026, -1220]])
            side = 5.5
        if profile == "WALK":
            footways.append(ribbon(line, width))
            continue
        flat[name] = ribbon(line, width)
        walks.append(ribbon(line, width + 2 * side))
    stage1 = []
    for road in spec["existingGuides"]:
        for a, b in zip(road["points"], road["points"][1:]):
            stage1.append([*a, *b, road["width"], False])
    routes, bays, wire, shelters = bake_routes(spec, roads, junctions, districts)
    for name, direction, distance_on_road in [
        ("Theatre", 1, 105),
        ("GardenRing", -1, 435),
        ("SchoolStreet", 1, 390),
        ("Housing", -1, 325),
        ("OldMarket", 1, 110),
        ("Workshops", 1, 450),
    ]:
        line, profile, width, walk = roads[name]
        p, u, n = frame(line, distance_on_road)
        n = (n[0] * direction, n[1] * direction)
        loc = lambda a, b: move(move(p, u, a), n, b)
        shape = Polygon(
            [
                loc(-41, width / 2 - 1),
                loc(-35, width / 2 + 14),
                loc(35, width / 2 + 14),
                loc(41, width / 2 - 1),
            ]
        )
        bays.append((shape, walk))
        for k in range(-29, 30, 10):
            lane_marks.append(
                [*xy(loc(k, width / 2 + 3)), *xy(loc(k, width / 2 + 12)), 0.26]
            )
    # Road intersections, parking and stops are fused before surface partitioning.
    for shape, width in bays:
        walks.append(shape.buffer(width, join_style="mitre"))
    for x, z, nx, nz in shelters:
        n = (nx, nz)
        t = (-nz, nx)
        walks.append(
            Polygon(
                [
                    move(move((x, z), n, i), t, j)
                    for i, j in ((-6, -13), (-6, 13), (7, 13), (7, -13))
                ]
            )
        )
    aprons = []
    for district in districts["districts"]:
        for obj in district["objects"]:
            if obj["name"] != "@Apron":
                continue
            pos, face = obj["at"], obj["face"]
            sideways = [-face[1], face[0]]
            half, depth = [size / 2 for size in obj["size"]]
            station = min(
                (line for line, prof, _, _ in roads.values() if prof != "WALK"),
                key=lambda line: line.distance(Point(pos)),
            )
            hit = station.interpolate(station.project(Point(pos))).coords[0]
            # Fused driveway joins the paved parking plate at its roadside edge.
            front = move(pos, face, depth)
            p1, p2 = move(front, sideways, -half), move(front, sideways, half)
            rear = move(pos, face, -depth)
            apron = Polygon(
                [p1, p2, move(rear, sideways, half), move(rear, sideways, -half)]
            )
            access = ribbon(LineString([pos, hit]), half * 2)
            aprons.extend([apron, access])
            maps.append([*xy(hit), *xy(pos), 2 * half, False])
    yard = box(*spec["drivingYard"]["bounds"])
    asphalt = join(list(flat.values()) + [b[0] for b in bays] + [yard] + aprons)
    envelope = join(walks + footways + [yard] + aprons)
    sidewalks = shapely.difference(envelope, asphalt, grid_size=0.001)
    tram = spec["tram"]
    west, east, z = tram["west"], tram["east"], tram["z"]
    for name, (line, prof, width, side) in roads.items():
        if name == "TramAvenue" or prof == "WALK":
            continue
        for geometry in components(line.intersection(roads["TramAvenue"][0])):
            if geometry.geom_type == "Point":
                rail_cross.append(
                    [geometry.x - width / 2 - 5, geometry.x + width / 2 + 5]
                )
    # Refuge crosswalks next to the stations connect both waiting platforms.
    station_cross = [[x + 34, x + 44] for x, label in tram["stops"]]
    crossings = rail_cross + station_cross
    gap = join([box(a, z - 60, b, z + 60) for a, b in crossings])
    median = box(west, z - 19, east, z + 19).difference(gap)
    asphalt = asphalt.difference(median)
    # A stop bay and an intersecting minor road can extend past the original
    # straight curb. Keep the pole base and the bus's forward obstacle sensor
    # clear of the paved running surface, while keeping the overhead wire.
    street_objects = shapely.STRtree(
        [
            (
                Polygon(row["corners"])
                if row.get("corners")
                else Point(row["at"]).buffer(1.4)
            )
            for district in districts["districts"]
            for row in district["objects"]
            if not row["name"].startswith("@")
        ]
    )
    for pole in wire[:-1]:
        wire_at, pole_at = pole[:2], pole[2:4]
        outward = unit(wire_at, pole_at)
        tangent = (-outward[1], outward[0])
        choices = (
            move(move(pole_at, outward, offset), tangent, along)
            for along in (0, 4, -4, 8, -8)
            for offset in range(0, 29)
        )
        for candidate in choices:
            position = Point(candidate)
            if asphalt.distance(position) >= 4.5 and not len(
                street_objects.query(position.buffer(0.6), predicate="intersects")
            ):
                pole[2:4] = xy(candidate)
                break
        else:
            pole.append(False)
    wire[-1] = wire[0]
    # Striping is omitted in junctions and crosswalk areas. No overlapping
    # decorative asphalt cards. Raised paint is a thin, non-colliding part.
    exclusions = join([p.buffer(29) for p in junctions])
    for name, (line, profile, width, side) in roads.items():
        if profile not in ("R4", "R2", "T6"):
            continue
        for s in range(13, int(line.length) - 10, 30):
            p, u, n = frame(line, s)
            if exclusions.distance(Point(p)) < 8:
                continue
            for dx in (
                [-31, 31]
                if profile == "T6"
                else ([-12, 0, 12] if profile == "R4" else [0])
            ):
                aa = move(p, n, dx)
                lane_marks.append([*xy(move(aa, u, -4)), *xy(move(aa, u, 4)), 0.36])
    for name, (line, profile, width, side) in roads.items():
        if profile not in ("R2", "R4"):
            continue
        for j in junctions:
            if line.distance(j) > 0.4:
                continue
            s = line.project(j)
            if 50 < s < line.length - 58:
                p, u, n = frame(line, s + 43)
                # At the tram avenue the avenue sidewalk is outside this offset.
                if abs(p[1] - z) < 70:
                    continue
                for k in range(-int(width / 2) + 2, int(width / 2) - 1, 4):
                    c = move(p, n, k)
                    zebras.append([*xy(move(c, u, -3)), *xy(move(c, u, 3)), 1.55])
    for x, label in tram["stops"]:
        for d in (-1, 1):
            for k in range(21, 43, 4):
                zebras.append([x + 34, z + d * k, x + 44, z + d * k, 1.6])
    # Standard Baked_Stage1 portal is planar at x=-171. Width and height match.
    assert abs(asphalt.intersection(box(-200, 140, -171, 164)).area) < 0.001
    # Preserve the owner's demo and all lots south of the station.
    assert envelope.intersection(box(-57.1, 486, 57, 1094)).area < 0.001
    assert asphalt.intersection(sidewalks).area < 0.05
    assert asphalt.intersection(median).area < 0.05

    def paint_polygon(row):
        return ribbon(LineString([row[:2], row[2:4]]), row[4])

    selected = []
    stripe_shapes = []
    for row in zebras:
        poly = paint_polygon(row)
        if asphalt.covers(poly) and not any(
            poly.intersects(other) for other in stripe_shapes[-50:]
        ):
            selected.append(row)
            stripe_shapes.append(poly)
    zebras = selected
    painted = shapely.STRtree(stripe_shapes)
    lane_marks = [
        row
        for row in lane_marks
        if asphalt.covers(paint_polygon(row))
        and not len(painted.query(paint_polygon(row), predicate="intersects"))
    ]
    data = dict(
        layers={
            "Asphalt": plates(asphalt),
            "Sidewalk": plates(sidewalks),
            "Median": plates(median),
        },
        maps=maps,
        stage1=stage1,
        bayLamps=spec["bayLamps"],
        marks=lane_marks,
        zebras=zebras,
        railCross=crossings,
        tram=tram,
        trolley=wire,
        shelters=shelters,
        shore=spec["shore"],
        school=spec["drivingYard"],
    )
    for name in ("Bus", "Trolley", "Minibus", "School"):
        path = LineString(routes[name]["points"])
        outside = path.difference(asphalt.buffer(0.09))
        assert outside.length < 0.01, (name, "vehicle outside paved road", outside.wkt)
    return data, routes


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / "build/city_v3")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    data, routes = bake(
        json.loads((HERE / "network.json").read_text()),
        json.loads((HERE / "districts.json").read_text()),
    )
    for name, content in (("streets", data), ("routes", routes)):
        (args.output / (name + ".json")).write_text(
            json.dumps(content, ensure_ascii=False, separators=(",", ":"))
        )
    print(
        {k: len(v) for k, v in data["layers"].items()},
        "routes",
        {k: len(v["points"]) for k, v in routes.items()},
    )


if __name__ == "__main__":
    main()
