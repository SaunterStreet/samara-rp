"""Plan additions against actual city parcels, parked models, pavement and job markers."""

from collections import Counter
import json, math, sys
from pathlib import Path
from shapely import union_all, STRtree
from shapely.geometry import Point, Polygon, LineString, box
from shapely.affinity import rotate, translate
from shapely.ops import nearest_points

HERE = Path(__file__).resolve().parent
V3 = HERE.parent / "city_v3"
sys.path.insert(0, str(V3))
from bake_streets import bake, plates, street_curve


def load(p):
    return json.loads(p.read_text())


def shape(at, w, d, angle=0):
    return translate(
        rotate(box(-w / 2, -d / 2, w / 2, d / 2), -angle, origin=(0, 0)), *at
    )


def xy(p):
    return [round(float(n), 3) for n in p]


def move(p, f, n):
    return [p[0] + f[0] * n, p[1] + f[1] * n]


def normal(o):
    return tuple(o["face"])


def yaw(f):
    return math.degrees(math.atan2(*f))


def right(f):
    return (f[1], -f[0])


def poly(coords):
    return Polygon(coords)


def union(geos):
    return union_all(geos, grid_size=0.001)


def rx(p):
    return p.coords[0]


def strips(a, b, w):
    return LineString([a, b]).buffer(w / 2, cap_style="flat")


def all_polys(g):
    if g.geom_type == "Polygon":
        yield g
    elif hasattr(g, "geoms"):
        for child in g.geoms:
            yield from all_polys(child)


def near_points(target, radius, step=4):
    x, z = target
    yield (x, z)
    for r in range(step, radius + 1, step):
        for i in range(0, max(8, round(math.tau * r / step))):
            a = i * math.tau / max(8, round(math.tau * r / step))
            yield (x + r * math.cos(a), z + r * math.sin(a))


class Plan:
    def __init__(self):
        self.net = load(V3 / "network.json")
        self.d = load(V3 / "districts.json")
        self.dims = load(V3 / "palette-dimensions.json")
        self.source, self.routes = bake(self.net, self.d)
        self.base = {
            k: union([poly(p) for p in rows])
            for k, rows in self.source["layers"].items()
        }
        self.tarmac = self.base["Asphalt"]
        self.walk = self.base["Sidewalk"]
        self.rows = {}
        self.archive = []
        self.obstacles = []
        self.solids = []
        self.added = []
        self.paved = []
        self.foot = []
        self.gardens = []
        self.lines = []
        self.guides = []
        self.qa = {}
        self.caps = []
        self.extras = load(HERE / "original-props.json")
        for dist in self.d["districts"]:
            region = dist["id"]
            for i, obj in enumerate(dist["objects"], 1):
                key = (region, f"{obj.get('id',obj['name'])}_{i:03d}")
                self.rows[key] = obj
        self.prepare_obstacles()
        self.roads = {}
        counts = Counter(tuple(p) for s in self.net["streets"] for p in s["points"])
        for s in self.net["streets"]:
            self.roads[s["id"]] = street_curve(
                s["points"], {p for p, n in counts.items() if n > 1}
            )

    def prepare_obstacles(self):
        private = [
            (k, o)
            for k, o in self.rows.items()
            if k[0] == "Private" and o["name"] == "Night_well"
        ]
        keep = [private[0]]
        while len(keep) < 12:
            keep.append(
                max(
                    (p for p in private if p not in keep),
                    key=lambda p: min(math.dist(p[1]["at"], q[1]["at"]) for q in keep),
                )
            )
        self.kept = {p[0] for p in keep}
        self.removedWells = []
        for key, o in self.rows.items():
            n = o["name"]
            if n == "@Apron":
                continue
            if (
                key[0] == "Industrial"
                and n
                in (
                    "metal_tool_chest",
                    "Night_loading_ramp",
                    "wooden_crate_02",
                    "Night_shipping_container",
                )
                or key[0] == "Private"
                and n == "Night_well"
                and key not in self.kept
            ):
                self.archive.append(key)
                if n == "Night_well":
                    self.removedWells.append((key, o))
                continue
            if o.get("corners"):
                g = poly(o["corners"])
            else:
                w, _, d = self.dims[n]
                sc = o.get("scale", 1)
                g = shape(o["at"], w * sc, d * sc, yaw(o["face"]))
            self.obstacles.append(g)
            if o.get("door") and o["name"] != "GasStation_Lakoil":
                self.obstacles.append(strips(o["door"], o["path"], o.get("wide", 5)))
        for n, x, z, w, d, angle in self.extras:
            if n == "Ladya_Niva":
                continue
            self.obstacles.append(shape((x, z), w + 0.4, d + 0.4, angle))
        for a in self.d["spec"]["addresses"]:
            for k, clearance in [("door", 6), ("bin", 2.7), ("mail", 2.2), ("curb", 6)]:
                if k in a:
                    self.obstacles.append(Point(a[k][:2]).buffer(clearance))
        for kind, spaces in self.d["spec"]["spaces"].items():
            for x, z, y in spaces:
                self.obstacles.append(shape((x, z), 12, 21, y))
        self.tree = STRtree(self.obstacles)

    def clear(self, g, *, road=False):
        if len(self.tree.query(g, predicate="intersects")):
            return False
        if any(g.intersects(a) for a in self.solids):
            return False
        if not road and (g.intersects(self.tarmac) or g.intersects(self.walk)):
            return False
        return True

    def add(
        self,
        src,
        at,
        angle,
        scale,
        group,
        kind="ground",
        *,
        radius=0,
        color=None,
        datum=None,
        clear=True,
        paint=None,
    ):
        w, _, d = self.dims[src]
        for p in near_points(at, radius):
            g = shape(p, w * scale + 0.6, d * scale + 0.6, angle)
            if clear and not self.clear(g, road=kind != "ground"):
                continue
            row = dict(
                source=src,
                at=xy(p),
                yaw=round(angle, 3),
                scale=scale,
                group=group,
                floor=kind,
            )
            if color:
                row["color"] = color
            if datum is not None:
                row["datum"] = datum
            if paint:
                row["paint"] = paint
            self.added.append(row)
            self.solids.append(g)
            return row
        return None

    def pavement(self, g, group):
        self.paved.append((g, group))

    def nearest_road(self, p, names=None):
        allowed = names or [
            s["id"]
            for s in self.net["streets"]
            if s["profile"] not in ("WALK", "T6", "HW")
        ]
        return min((self.roads[n] for n in allowed), key=lambda a: a.distance(Point(p)))

    def join_drive(self, p, street, width, group):
        hit = rx(street.interpolate(street.project(Point(p))))
        self.pavement(strips(hit, p, width), group)
        self.guides.append([*xy(hit), *xy(p), width])
        return hit

    def fuel(self):
        o = self.rows["Business", "Fuel_006"]
        site = poly(o["corners"]).buffer(2, join_style="mitre")
        self.pavement(site, "Fuel")
        f = normal(o)
        t = right(f)
        for sign in (-1, 1):
            head = move(move(o["door"], t, sign * 37), f, -7)
            self.join_drive(head, self.roads["StationLink"], 15, "Fuel")
            # Directional line and two arrow wings are inset into each access.
            tail = move(head, f, 7)
            tip = move(tail, f, sign * 8)
            self.lines.append([*xy(tail), *xy(tip), 0.36])
            for side in (-1, 1):
                self.lines.append(
                    [
                        *xy(tip),
                        *xy(move(move(tip, f, -sign * 2.7), t, side * 1.35)),
                        0.36,
                    ]
                )
        for j in range(4):
            p = move(move(o["at"], f, -56 + 16 * j), t, 25)
            self.lines.append([*xy(p), *xy(move(p, t, 12)), 0.25])

    def industry(self):
        count = 0
        for key, o in self.rows.items():
            if (
                key[0] != "Industrial"
                or o["name"]
                not in (
                    "Night_warehouse",
                    "Factory_Workshop",
                    "In_Abandoned_Soviet_Barn",
                )
                or not o.get("door")
            ):
                continue
            if count >= 12:
                break
            f = normal(o)
            t = right(f)
            angle = yaw(f)
            w = math.dist(*o["corners"][:2])
            for sg in (-1, 1):
                c = move(move(o["door"], t, sg * min(w * 0.26, 23)), f, 11)
                pad = shape(c, 17, 14, angle)
                if not self.clear(pad.buffer(0.4), road=False):
                    continue
                group = f"Loading{count+1:02}"
                self.pavement(pad, group)
                self.add(
                    "Night_loading_ramp",
                    move(c, f, -2),
                    angle,
                    0.65,
                    group,
                    "asphalt",
                    clear=False,
                )
                self.add(
                    "metal_tool_chest",
                    move(c, t, sg * 6.4),
                    angle,
                    1,
                    group,
                    "asphalt",
                    clear=False,
                )
                if count % 2 == 0:
                    at = move(c, t, -sg * 19)
                    container = self.add(
                        "Night_shipping_container", at, angle, 0.78, group, radius=25
                    )
                    if container:
                        self.pavement(
                            self.solids[-1].buffer(1.3, join_style="mitre"), group
                        )
                # The apron extends to the frontage; buildings and active routes stay intact.
                near = rx(
                    self.walk.boundary.interpolate(self.walk.boundary.project(Point(c)))
                )
                if math.dist(c, near) < 38:
                    self.pavement(strips(c, near, 9), group)
                side = move(c, t, -sg * 15)
                self.add("Night_metal_fence_gate", side, angle, 0.84, group, radius=5)
                count += 1
                break
        # Existing warehouses get a fence parallel to their service area;
        # gates stay open at the driving aisle.
        for region in sorted({o["group"] for o in self.added}):
            items = [o for o in self.added if o["group"] == region]
            p = items[0]["at"]
            angle = items[0]["yaw"]
            f = (math.sin(math.radians(angle)), math.cos(math.radians(angle)))
            target = move(move(p, f, 7), right(f), 18)
            self.add(
                "modular_chainlink_fence", target, angle + 90, 0.52, region, radius=7
            )
        self.qa["loadingSites"] = count

    def yards(self):
        sizes = {
            "LilacYard": (463, 805),
            "PoplarYard": (903, 1030),
            "NewEstateYard": (1530, 1035),
        }
        sports = [
            "Night_swings",
            "Night_slide_soviet",
            "Night_carousel",
            "Night_outdoor_balance",
            "Night_pull_up_bars",
            "Night_clothesline",
            "Night_bench_park",
            "Night_bench_wood",
            "Night_soviet_bin",
            "Tree_Birch",
            "Tree_Apple",
            "Bush_Round",
        ]
        cars = [
            "Voz_2101",
            "Hondach_Hatch",
            "Voz_2107",
            "Volzhanka_3110",
            "Taiota_Sedan",
            "Ladya_Niva",
        ]
        tones = ["#829897", "#a6a7a0", "#9b7168", "#657f98", "#8c8967", "#816f78"]
        for j, (street, anchor) in enumerate(sizes.items()):
            line = self.roads[street]
            s = line.project(Point(anchor))
            group = street
            for k in range(6):
                match = False
                for ds in [
                    0,
                    12,
                    -12,
                    24,
                    -24,
                    36,
                    -36,
                    52,
                    -52,
                    72,
                    -72,
                    96,
                    -96,
                    120,
                    -120,
                ]:
                    span = max(12, min(line.length - 12, s + (k - 2) * 23 + ds))
                    a = rx(line.interpolate(span - 3))
                    b = rx(line.interpolate(span + 3))
                    dist = math.dist(a, b)
                    f = ((b[0] - a[0]) / dist, (b[1] - a[1]) / dist)
                    for sign in (-1, 1):
                        side = right(f)
                        base = rx(line.interpolate(span))
                        at = move(base, side, sign * 18)
                        pad = shape(at, 10, 19, yaw(f))
                        g = pad.buffer(0.5)
                        if not self.clear(g):
                            continue
                        self.pavement(union([pad, strips(base, at, 18)]), group)
                        self.add(
                            cars[(k + j) % 6],
                            at,
                            yaw(f) + (180 if k % 3 == 0 else 0),
                            0.91,
                            group,
                            "asphalt",
                            paint=tones[(k + j) % 6],
                            clear=False,
                        )
                        match = True
                        break
                    if match:
                        break
            for k, name in enumerate(sports):
                ang = k * 2.399 + j * 0.65
                at = (
                    anchor[0] + math.cos(ang) * (18 + k % 4 * 5),
                    anchor[1] + math.sin(ang) * (18 + k % 4 * 5),
                )
                obj = self.add(
                    name,
                    at,
                    math.degrees(ang) + 28,
                    0.87 if k < 6 else 0.95,
                    group,
                    radius=94,
                )
                if obj and k < 4:
                    g = self.solids[-1].buffer(2.4, join_style="round")
                    self.gardens.append((g, "PlaySand"))
            # Garnish the actual sanitation collection with a fixed bin behind
            # the working marker, preserving room for the server-spawned bin.
            bins = [a for a in self.d["spec"]["addresses"] if a.get("bin")]
            target = min(bins, key=lambda a: math.dist(anchor, a["bin"][:2]))
            self.add(
                "In_Wheeled_Bin_02",
                target["bin"][:2],
                target["bin"][2],
                0.86,
                group,
                radius=36,
            )
        self.qa["courts"] = list(sizes)
        # Bench and litter basket for each actual residential entrance.
        for a in self.d["spec"]["addresses"]:
            if a.get("room") not in (
                "ApartmentKhrushchev",
                "ApartmentPanel",
                "ApartmentModern",
                "Dormitory",
            ):
                continue
            if a["id"] in ("Porch001", "Porch002", "Porch003"):
                continue
            p = a["door"][:2]
            angle = math.radians(a["door"][2])
            f = (-math.sin(angle), -math.cos(angle))
            t = right(f)
            for name, dist in [("Night_bench_wood", 9), ("Night_soviet_bin", 13.5)]:
                target = move(move(p, f, 4), t, dist)
                # Two doors moved laterally onto actual façade triangles, measured
                # in Studio. Keep the basket on the planted side of the new path.
                surveyed = {
                    "Porch004": ((285.184, 596.186), (-0.999712, 0.023993)),
                    "Porch009": ((982.516, 1262.377), (0.987428, -0.158069)),
                }
                if name == "Night_soviet_bin" and a["id"] in surveyed:
                    entry, out = surveyed[a["id"]]
                    target = move(move(entry, out, 6.5), right(out), 12)
                self.add(
                    name,
                    target,
                    yaw(f),
                    0.82,
                    "PorchFurniture",
                    radius=22,
                )
        self.garages()

    def garages(self):
        existing = self.rows["Residential", "Garage_001"]
        group = "GarageCourt"
        row = existing["at"]
        a = math.radians(4.77)
        u = (math.cos(a), -math.sin(a))
        normal = (math.sin(a), math.cos(a))
        # Existing garage row opens towards the city. Build a parallel two-sided aisle.
        for distance in (39, 75):
            for delta in (-29, 29):
                at = move(move(row, normal, distance), u, delta)
                name = "In_Soviet_Garages_Block_Psx"
                angle = 4.77 + (0 if distance == 39 else 180)
                self.add(name, at, angle, 0.76, group, radius=8)
        start = move(move(row, normal, 57), u, -70)
        end = move(move(row, normal, 57), u, 68)
        self.pavement(strips(start, end, 19), group)
        outside = move(row, u, -72)
        elbow = move(outside, normal, 56)
        self.pavement(strips(elbow, move(outside, normal, -11), 18), group)
        self.join_drive(move(outside, normal, -11), self.roads["SouthBank"], 16, group)

    def country(self):
        counts = Counter()
        names = [
            "Night_shed",
            "Tree_Apple",
            "Voz_2106",
            "planter_box_03",
            "Night_shed",
            "Tree_Apple",
            "Hondach_Hatch",
            "Bush_Tall",
        ]
        for i, (key, o) in enumerate(self.removedWells):
            name = names[i % len(names)]
            p = o["at"]
            ang = yaw(o["face"])
            group = "DachaPlots"
            if i % 5 in (0, 3):
                for at in near_points(p, 20):
                    bed = shape(at, 8, 12, ang)
                    if self.clear(bed):
                        self.gardens.append((bed, "Vegetables"))
                        self.solids.append(bed)
                        for lane in (-2.4, 0, 2.4):
                            base = move(at, right(o["face"]), lane)
                            for dz in (-3.4, 1, 4):
                                self.add(
                                    "shrub_02",
                                    move(base, o["face"], dz),
                                    ang + lane * 7,
                                    0.27,
                                    group,
                                    clear=False,
                                )
                        counts["vegetableBeds"] += 1
                        break
            else:
                obj = self.add(
                    name,
                    p,
                    ang,
                    0.78 if name == "Night_shed" else 0.91,
                    group,
                    radius=28,
                )
                if obj:
                    counts[name] += 1
                    if name in ("Voz_2106", "Hondach_Hatch"):
                        self.gardens.append((self.solids[-1].buffer(1), "Gravel"))
        self.qa["privateReplacements"] = dict(counts)

    def infill(self):
        for anchor, group, choices in [
            (
                (2505, -255),
                "DepotStoreyards",
                [
                    "Night_warehouse",
                    "In_Metal_Garage_02",
                    "Night_shipping_container",
                    "Night_shipping_container",
                    "Night_metal_fence_gate",
                ],
            ),
            (
                (2500, -75),
                "DepotWorkshops",
                [
                    "Night_site_cabin",
                    "In_Metal_Garage_03",
                    "Night_shipping_container",
                    "Night_concrete_fence",
                ],
            ),
            (
                (700, 1386),
                "GarageAllotments",
                [
                    "Night_shed",
                    "Tree_Apple",
                    "Night_clothesline",
                    "planter_box_03",
                    "Night_bench_wood",
                    "Tree_Apple",
                ],
            ),
            (
                (426, 1355),
                "NeighbourhoodPark",
                [
                    "Night_outdoor_rower",
                    "Night_pull_up_bars",
                    "Night_swings",
                    "Night_wooden_bench",
                    "Tree_Maple",
                    "Tree_Birch",
                    "Bush_Round",
                    "Night_soviet_bin",
                ],
            ),
        ]:
            for k, n in enumerate(choices):
                if n not in self.dims:
                    n = "Night_bench_wood"
                a = k * 2.4
                target = move(anchor, (math.cos(a), math.sin(a)), k * 7)
                obj = self.add(
                    n,
                    target,
                    18 if group.startswith("Depot") else k * 23,
                    0.78 if n == "Night_warehouse" else 0.9,
                    group,
                    radius=96,
                )
                if obj and (group.startswith("Depot") or k < 3):
                    footprint = self.solids[-1]
                    apron = footprint.buffer(3, join_style="mitre")
                    if group.startswith("Depot"):
                        self.pavement(apron, group)
                    else:
                        self.gardens.append((apron, "Gravel"))
            if group.startswith("Depot"):
                rows = [o for o in self.added if o["group"] == group]
                base = rows[0]["at"]
                street = self.nearest_road(base, ["Workshops", "WorksYard"])
                # Plan a shared approach around existing parcels, with clear junctions.
                self.service_connection(base, street, group, rows)
                for side in (-1, 1):
                    fence = self.add(
                        "modular_chainlink_fence",
                        move(base, (0.94, -0.34), side * 41),
                        18,
                        0.8,
                        group,
                        radius=15,
                    )
                    if fence:
                        self.add(
                            "modular_chainlink_fence",
                            move(fence["at"], (0.95, -0.31), side * 24),
                            18,
                            0.8,
                            group,
                            radius=5,
                        )
                        self.add(
                            "Night_metal_fence_gate",
                            move(fence["at"], (-0.31, -0.95), 12),
                            108,
                            0.85,
                            group,
                            radius=7,
                        )
            else:
                # A footpath to the nearest public sidewalk gives the pocket park a real entrance.
                rows = [o for o in self.added if o["group"] == group]
                near = nearest_points(self.walk, Point(anchor))[0]
                self.foot.append(strips(rx(near), rows[0]["at"], 4))

    def service_connection(self, base, street, group, rows):
        first = rows[0]
        w, _, d = self.dims[first["source"]]
        slab = shape(base, w * first["scale"], d * first["scale"], first["yaw"])
        # The driveway terminates outside the facade. Keep the entire 12-stud
        # access lane away from both existing and new warehouse buildings.
        # A 12-stud driving corridor: grid search in free space, then remove
        # unnecessary bends only if the whole swept lane remains unobstructed.
        import heapq
        from shapely.prepared import prep

        blockers = [poly(o["corners"]) for o in self.rows.values() if o.get("corners")]
        for obj in self.added:
            if obj["group"] == group and obj is not first:
                sw, _, sd = self.dims[obj["source"]]
                blockers.append(
                    shape(obj["at"], sw * obj["scale"], sd * obj["scale"], obj["yaw"])
                )
        blockers.append(slab)
        selection = Point(base).buffer(760)
        field = prep(
            union(
                [
                    p.buffer(6.25, join_style="mitre")
                    for p in blockers
                    if p.intersects(selection)
                ]
            )
        )
        queue = []
        cost = {}
        parents = {}

        def clear(a, b):
            return not field.intersects(LineString([a, b]))

        def grid(point):
            return tuple(round(v / 8) * 8 for v in point)

        for delta in range(-490, 491, 10):
            q = rx(
                street.interpolate(
                    max(1, min(street.length - 1, street.project(Point(base)) + delta))
                )
            )
            node = grid(q)
            if node not in cost and clear(q, node):
                cost[node] = 0
                parents[node] = q
                heapq.heappush(queue, (0, node))
        portals = []
        for i in range(48):
            q = rx(slab.buffer(9).exterior.interpolate(i / 48, normalized=True))
            v = grid(q)
            if not field.intersects(Point(q)) and clear(v, q):
                portals.append((v, q))
        goals = dict(portals)
        end = None
        while queue:
            dist, node = heapq.heappop(queue)
            if dist != cost[node]:
                continue
            if node in goals:
                end = node
                break
            for dx, dz in (
                (8, 0),
                (-8, 0),
                (0, 8),
                (0, -8),
                (8, 8),
                (8, -8),
                (-8, 8),
                (-8, -8),
            ):
                next_node = (node[0] + dx, node[1] + dz)
                if math.dist(next_node, base) > 740 or not clear(node, next_node):
                    continue
                after = dist + math.hypot(dx, dz)
                if after < cost.get(next_node, 1e30):
                    cost[next_node] = after
                    parents[next_node] = node
                    heapq.heappush(queue, (after, next_node))
        assert end, (group, "no 12-stud access lane clear of buildings")
        steps = [goals[end], end]
        while cost[steps[-1]] > 0:
            steps.append(parents[steps[-1]])
        steps.append(parents[steps[-1]])
        steps.reverse()
        reduced = [steps[0]]
        i = 0
        while i < len(steps) - 1:
            j = len(steps) - 1
            while j > i + 1 and not clear(steps[i], steps[j]):
                j -= 1
            reduced.append(steps[j])
            i = j
        route = LineString(reduced)
        self.pavement(slab.buffer(9, join_style="mitre"), group)
        self.pavement(route.buffer(6, cap_style="flat"), group)
        for a, b in zip(route.coords, list(route.coords)[1:]):
            self.guides.append([*xy(a), *xy(b), 12])

    def footways(self):
        # The original sidewalks are 7 studs wide; extend both same-height edges
        # past the seam, widening the verges at its grassy outside corners.
        for z in (136.5, 167.5):
            self.foot.append(
                Polygon(
                    [
                        (-171, z - 3.5),
                        (-141, z - 4.4),
                        (-113, z - 3.5),
                        (-113, z + 3.5),
                        (-141, z + 4.4),
                        (-171, z + 3.5),
                    ]
                )
            )
        # A through pedestrian link and a small paved sitting place give the
        # outside corner of the owner's seam a destination on the new side.
        bench = self.add(
            "Night_bench_park", (-141, 183), -9, 0.91, "StationSeam", radius=10
        )
        tree = self.add("Tree_Apple", (-128, 190), -23, 0.72, "StationSeam", radius=28)
        if bench:
            bx, bz = bench["at"]
            self.foot.append(
                union(
                    [
                        LineString(
                            [
                                (-166, 168),
                                (bx - 9, bz - 1),
                                (bx + 7, bz - 1),
                                (-115, 168),
                            ]
                        ).buffer(2.6),
                        Point(bx, bz).buffer(5.5),
                    ]
                )
            )
            self.add(
                "Night_soviet_bin", (bx + 7, bz + 1), 0, 0.88, "StationSeam", radius=5
            )
        # Isolated geometric endpoints are capped at each side with a rounded
        # paved planting/turning area; endpoints joining another road are left open.
        for s in self.net["streets"]:
            name = s["id"]
            line = self.roads[name]
            width, side = self.net["profiles"][s["profile"]]
            for end in (0, 1):
                at = rx(line.interpolate(line.length if end else 0))
                point = Point(at)
                if any(
                    point.distance(other) < 0.1
                    for key, other in self.roads.items()
                    if key != name
                ):
                    continue
                if (
                    name.startswith("Station")
                    and at[0] <= -171
                    and (at[1] in (152, 475, -475) or at[1] < -600)
                ):
                    continue
                if name in ("RiversideHighway",):
                    continue
                # SchoolAccess ends inside the paved driving course, not on grass.
                if name == "SchoolAccess":
                    continue
                back = rx(line.interpolate(line.length - 6 if end else 6))
                length = math.dist(at, back)
                u = ((at[0] - back[0]) / length, (at[1] - back[1]) / length)
                cap_width = width if s["profile"] == "WALK" else width + 2 * side
                # Join the two sidewalks with a rounded end returning to the other side.
                if s["profile"] == "WALK":
                    g = point.buffer(cap_width * 0.62, quad_segs=8)
                else:
                    g = LineString([move(at, u, -2.5), at]).buffer(
                        cap_width / 2, quad_segs=8
                    )
                self.foot.append(g)
                self.caps.append([name, end, *xy(at)])
        self.qa["terminals"] = self.caps

    def save(self, path):
        self.fuel()
        self.industry()
        self.yards()
        self.country()
        self.infill()
        self.footways()
        buildings = union(
            [
                poly(o["corners"])
                for o in self.rows.values()
                if o.get("corners") and o["name"] != "GasStation_Lakoil"
            ]
        )
        approaches = union(
            [
                strips(o["door"], o["path"], o.get("wide", 5))
                for o in self.rows.values()
                if o.get("door") and o["name"] != "GasStation_Lakoil"
            ]
        )
        # Continue the driven width into each apron. With flat-ended lanes,
        # the outside wheel otherwise reaches bare Terrain at the angled join.
        for x, z, tx, tz, width in self.guides:
            dist = math.hypot(tx - x, tz - z)
            forward = ((tx - x) / dist, (tz - z) / dist)
            self.pavement(strips((tx, tz), move((tx, tz), forward, 3.5), width), "ApronJoin")
        # Existing foot ramps retain their own inclined surfaces at each door.
        asphalt = union([g for g, _ in self.paved]).difference(
            union([self.tarmac, buildings.buffer(0.05), approaches])
        )

        oldwalk = self.walk
        extra_foot = union(self.foot).difference(
            union(
                [
                    oldwalk,
                    self.tarmac,
                    asphalt,
                    self.base["Median"],
                    buildings,
                    approaches,
                ]
            )
        )
        sidewalk = oldwalk.difference(
            union([self.tarmac, asphalt, self.base["Median"]])
        )
        gardenShapes = {}
        for material in ["PlaySand", "Vegetables", "Gravel"]:
            g = union([x for x, m in self.gardens if m == material]).difference(
                union(
                    [self.tarmac, asphalt, sidewalk, extra_foot, *gardenShapes.values()]
                )
            )
            gardenShapes[material] = g
        segments = lambda g: plates(g) if g.area > 0.02 else []
        self.qa.update(
            {
                "archived": len(self.archive),
                "objects": dict(Counter(o["group"] for o in self.added)),
            }
        )
        output = {
            "archive": self.archive,
            "objects": self.added,
            "lines": self.lines,
            "guides": self.guides,
            "asphalt": segments(asphalt),
            "sidewalk": segments(sidewalk),
            "walkNew": segments(extra_foot),
            "soil": {k: segments(v) for k, v in gardenShapes.items()},
            "caps": self.caps,
            "qa": self.qa,
        }
        old = self.rows["Historic", "stalinka_083"]
        name = "Night_house_brick"
        scale = 1
        front = move(old["door"], old["face"], -1.8)
        output["theatre"] = dict(
            source=name,
            scale=scale,
            yaw=yaw(old["face"]),
            at=xy(move(front, old["face"], -self.dims[name][2] * scale / 2)),
        )
        output["stops"] = self.net["tram"]["stops"]
        output["version"] = "environment-1"
        output["accessRevision"] = 2
        path.write_text(
            json.dumps(output, ensure_ascii=False, separators=(",", ":")) + "\n"
        )
        print(json.dumps(self.qa, ensure_ascii=False))


if __name__ == "__main__":
    path = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE / "environment.json"
    Plan().save(path)
