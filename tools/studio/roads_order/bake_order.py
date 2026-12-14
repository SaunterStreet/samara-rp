"""Bake the traffic layout against the same geometry used by city_v3/bake_streets.py."""

from collections import Counter, defaultdict
import json, math, sys, hashlib
from pathlib import Path
from shapely.geometry import Point, LineString, Polygon
from shapely import STRtree, union_all
from shapely.ops import substring

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE.parent / "city_v3"))
from bake_streets import street_curve, frame, move, xy, unit, bake
from street_names import NAMES

NAMES = {
    **NAMES,
    "Stage1_North": "Северный проезд",
    "Stage1_East": "Вокзальный проезд",
    "Stage1_South": "Южный проезд вокзала",
    "Stage1_West": "Западный проезд вокзала",
    "Stage1_StationStreet": "Вокзальная улица",
}
NET = json.loads((HERE.parent / "city_v3/network.json").read_text())
DIST = json.loads((HERE.parent / "city_v3/districts.json").read_text())
WIDTH = NET["profiles"]
COUNTS = Counter(tuple(p) for s in NET["streets"] for p in s["points"])
SHARED = {p for p, n in COUNTS.items() if n > 1}
MOTOR = {
    s["id"]: (street_curve(s["points"], SHARED), s["profile"])
    for s in NET["streets"]
    if s["profile"] != "WALK"
}
MOTOR.update(
    {
        s["id"]: (LineString(s["points"]), "R2")
        for s in NET["existingGuides"]
        if "Parking" not in s["id"]
    }
)
PRIORITY = ["T6", "HW", "R4", "R2", "YD2", "YD"]


def at(name, s, d=1):
    line = MOTOR[name][0]
    p, u, n = frame(line, max(0, min(line.length, s)))
    return p, (u[0] * d, u[1] * d), (n[0] * d, n[1] * d)


def junctions():
    nodes = {}
    for i, (a, (line, _)) in enumerate(MOTOR.items()):
        for b, (other, _) in list(MOTOR.items())[:i]:
            cut = line.intersection(other)
            for g in getattr(cut, "geoms", [cut]):
                if g.geom_type != "Point" or g.is_empty:
                    continue
                pos = tuple(round(n, 1) for n in g.coords[0])
                nodes.setdefault(pos, set()).update([a, b])
    # Separate controlled pedestrian crossings at the school gate, station and market.
    for p, n in [
        ((-756, -684), "TramAvenue"),
        ((-785, 152), "Stage1_StationStreet"),
        ((-336, -684), "TramAvenue"),
    ]:
        nodes.setdefault(p, set()).add(n)
    nodes[(1026, -1284.717)] = {"RiversideHighway"}
    for (x, z), ids in sorted(nodes.items()):
        arms = []
        for street in sorted(ids, key=lambda a: (PRIORITY.index(MOTOR[a][1]), a)):
            line, prof = MOTOR[street]
            k = line.project(Point(x, z))
            if k > 7:
                arms.append((street, 1, k))
            if k < line.length - 7:
                arms.append((street, -1, k))
        ped = len(ids) == 1
        if len(arms) < 3 and not ped and not any(n == "TramAvenue" for n in ids):
            continue
        signal = (
            "TramAvenue" in ids
            or ped
            or ids >= {"GardenRing", "Exchange"}
            or ids >= {"Wharf", "RiversideHighway"}
            or ids >= {"SchoolAccess", "SchoolStreet"}
            or ids >= {"GardenRing", "SchoolStreet"}
            or ids >= {"OldMarket", "Merchant"}
            or ids >= {"OldMarket", "Council"}
            or ids >= {"StationLink", "Merchant"}
            or ids >= {"Stage1_East", "Stage1_StationStreet"}
        )
        yield [x, z], ids, arms, signal


if __name__ == "__main__" and "--nodes" in sys.argv:
    for p, ids, arms, s in junctions():
        if s or len(ids) > 2:
            print(p, sorted(ids), len(arms), s)

RANK = {k: i for i, k in enumerate(PRIORITY)}
SIGN = {
    "Main": "In_Road_Sign_18",
    "Yield": "In_Road_Sign_32",
    "Stop": "In_Road_Sign_Classic_03",
    "Cross": "In_Road_Sign_21",
    "Parking": "In_Road_Sign_20",
    "StopBus": "In_Road_Sign_25",
    "NoEntry": "In_Road_Sign_04",
    "OneWay": "In_Road_Sign_19",
    "Limit40": "In_Road_Sign_15",
}


def limit(st):
    profile = MOTOR[st][1]
    return (
        90
        if profile == "HW"
        else 20 if profile in ("YD", "YD2") else 40 if st == "SchoolStreet" else 60
    )


def direction(st, other, u):
    # arm departure from the junction
    v = at(other[0], other[2], -other[1])[1]
    cross = u[0] * v[1] - u[1] * v[0]
    dot = u[0] * v[0] + u[1] * v[1]
    return (
        None
        if dot < -0.85
        else (
            "Straight"
            if abs(cross) < 0.55 and dot > 0
            else "Right" if cross > 0 else "Left"
        )
    )


def geom(glyphs=None):
    p = HERE.parent / "city_v3"
    base, routes = bake(NET, DIST)
    env = json.loads((HERE.parent / "city_fixes/environment.json").read_text())
    asphalt = union_all(
        [Polygon(v) for v in base["layers"]["Asphalt"] + env["asphalt"]],
        grid_size=0.002,
    )
    paint = []
    signs = []
    points = []
    lines = []
    cameras = []
    crossings = []
    speeds = []
    nodes = list(junctions())

    def stripe(a, b, w, kind):
        if math.dist(a, b) > 0.12:
            paint.append([*xy(a), *xy(b), round(w, 3), kind])

    def sign(kind, pos, u, label=""):
        signs.append(
            dict(
                kind=kind,
                at=xy(pos),
                u=xy(u),
                text=label,
                source=SIGN.get(kind, "In_Sign_Pole_01"),
            )
        )

    def head(id, group, pos, u, kind, equipment=None):
        points.append(
            dict(
                id=id, group=group, at=xy(pos), u=xy(u), kind=kind, equipment=equipment
            )
        )

    def passage(st, p, u, n, w, station, stand):
        if any(math.dist(p, q) < 4 for q in crossings):
            return
        crossings.append(p)
        if not station:
            for i in range(-round(w / 2) + 2, round(w / 2), 4):
                if MOTOR[st][1] == "T6" and abs(i) < 19:
                    continue
                pos = move(p, n, i)
                stripe(move(pos, u, -3.5), move(pos, u, 3.5), 1.75, "Crosswalk")
        if not station:
            sign("Cross", move(move(p, n, w / 2 + 1.65), u, -5), u)
            sign("Cross", move(move(p, n, -w / 2 - 1.65), u, 5), [-u[0], -u[1]])

    def zone(st):
        prof = MOTOR[st][1]
        return prof in ("YD", "YD2")

    junction_data = []
    for pos, ids, arms, regulated in nodes:
        jid = (
            "J_"
            + str(round(pos[0])).replace("-", "m")
            + "_"
            + str(round(pos[1])).replace("-", "m")
        )
        main = arms[0][0]
        if len(ids) > 1:
            same = [s for s in ids if RANK[MOTOR[s][1]] == RANK[MOTOR[main][1]]]
            main = max(
                same, key=lambda s: (sum(a[0] == s for a in arms), MOTOR[s][0].length)
            )
        tram = "TramAvenue" in ids
        north = "RiversideHighway" in ids and pos[1] < -1100
        exchange = tram and "Exchange" in ids
        main_arm = next(a for a in arms if a[0] == main)
        main_dir = at(main, main_arm[2], main_arm[1])[1]
        stationary = len(ids) == 1
        if regulated:
            junction_data.append(
                dict(
                    id=jid,
                    at=pos,
                    roads=[NAMES[n] for n in sorted(ids)],
                    tramA=tram or (north and "Wharf" in ids),
                    tramB=exchange,
                    offset=len(junction_data) * 13 % 51,
                )
            )
        for idx, (st, d, k) in enumerate(arms):
            line, pr = MOTOR[st]
            w, walk = WIDTH[pr]
            sideways = max([WIDTH[MOTOR[m][1]][0] / 2 for m in ids if m != st] + [0])
            along = 0 if stationary else sideways + 10
            distance_to_line = along + 10

            def section(distance):
                return at(st, k - distance * d, d)

            p, u, n = section(distance_to_line)
            group = "A" if abs(u[0] * main_dir[0] + u[1] * main_dir[1]) > 0.72 else "B"
            # Both other names at the two ends of the avenue are the same continuous north/south axis.
            if not stationary:
                where, v, nv = section(distance_to_line + 9)
                rule = (
                    "Main"
                    if st == main
                    else (
                        "Stop"
                        if not regulated and (zone(st) or (idx == 0 and st != main))
                        else "Yield"
                    )
                )
                sign(rule, move(where, nv, w / 2 + 1.55), v)
            else:
                rule = ""
            if regulated or rule == "Stop":
                low = 19 if pr == "T6" else 0.40
                high = w / 2 - 0.45
                stripe(move(p, n, low), move(p, n, high), 0.62, "StopLine")
                center = move(p, n, (high + low) / 2)
                where = move(p, n, w / 2 + 1.8)
                if regulated:
                    tag = jid + "_" + str(idx + 1)
                    lines.append(
                        dict(
                            id=tag,
                            junction=jid,
                            group=group,
                            at=xy(center),
                            u=xy(u),
                            width=round(high - low + 0.70, 3),
                            street=NAMES[st],
                            mode="Road",
                            monitored=True,
                        )
                    )
                    head(jid, "Vehicle" + group, where, u, "Vehicle", tag)
                    cameras.append(
                        dict(id=tag, at=xy(where), u=xy(u), kind="Red", junction=jid)
                    )
                    if pr in ("T6", "R4", "HW") and not stationary:
                        o, v, cross = section(distance_to_line + 17)
                        actions = set(
                            filter(
                                None,
                                [direction(st, a, v) for a in arms if a != (st, d, k)],
                            )
                        )
                        for lane, offset in [
                            ("Left", low + (high - low) * 0.25),
                            ("Right", low + (high - low) * 0.75),
                        ]:
                            center = move(o, cross, offset)
                            left, straight, right = (
                                lane == "Left" and "Left" in actions,
                                "Straight" in actions,
                                lane == "Right" and "Right" in actions,
                            )
                            if not any((left, straight, right)):
                                continue
                            if glyphs is not None:
                                glyphs.append(
                                    (tag + lane, center, v, left, straight, right)
                                )
                            stripe(
                                move(center, v, -3), move(center, v, 2), 0.48, "Arrow"
                            )
                            for turn in (
                                ([0] if straight else [])
                                + ([-1] if left else [])
                                + ([1] if right else [])
                            ):
                                vec = (
                                    v
                                    if turn == 0
                                    else [cross[0] * turn, cross[1] * turn]
                                )
                                perp = (-vec[1], vec[0])
                                tip = move(move(center, v, 2), vec, 2.5)
                                if turn:
                                    stripe(move(center, v, 2), tip, 0.48, "Arrow")
                                for f in [-1, 1]:
                                    stripe(
                                        tip,
                                        move(move(tip, vec, -1.6), perp, f * 0.85),
                                        0.45,
                                        "Arrow",
                                    )
            if regulated:
                cp, cu, cn = section(along)
                if not stationary or d == 1:
                    passage(
                        st,
                        cp,
                        cu,
                        cn,
                        w,
                        st == "Stage1_StationStreet" and stationary,
                        stationary,
                    )
                    for signside in [-1, 1]:
                        eye = move(
                            move(cp, cn, signside * (w / 2 + 2.55)), cu, signside * 3
                        )
                        head(
                            jid,
                            "Pedestrian",
                            eye,
                            [signside * cn[0], signside * cn[1]],
                            "Pedestrian",
                        )
            if zone(st):
                a, v, nn = section(distance_to_line + 25)
                sign("ResidentialEnd", move(a, nn, w / 2 + 1.3), v)
                depart = (-v[0], -v[1])
                sign("Residential", move(a, nn, -w / 2 - 1.3), depart)
                a, v, nn = section(distance_to_line + 39)
                sign("Limit20", move(a, nn, -w / 2 - 1.3), [-v[0], -v[1]])
            if tram and regulated and st == "TramAvenue":
                rail, u, n = section(along + 8)
                at_rail = move(rail, n, 7)
                tag = jid + "_Rail" + str(idx + 1)
                lines.append(
                    dict(
                        id=tag,
                        junction=jid,
                        group="TramA",
                        at=xy(at_rail),
                        u=xy(u),
                        width=6,
                        street=NAMES[st],
                        mode="Tram",
                        monitored=False,
                    )
                )
                head(jid, "TramA", move(rail, n, 12.5), u, "Tram")
    # Derive branch approaches from real track, upstream of the conflict.
    track = json.loads((HERE / "transit-network.json").read_text())["track"]

    def rail_approach(jid, key, conflict, distance, group, line=None):
        if line is None:
            line = LineString(track[key]["points"])
        at_s = line.project(Point(conflict)) - distance
        p, u, n = frame(line, max(0, min(line.length - 0.01, at_s)))
        tag = jid + "_" + key
        lines.append(
            dict(
                id=tag,
                junction=jid,
                group=group,
                at=xy(p),
                u=xy(u),
                width=6,
                street="Трамвайные пути",
                mode="Tram",
                monitored=False,
            )
        )
        head(jid, group, move(p, n, 5.5), u, "Tram")

    for item in junction_data:
        jid = item["id"]
        if jid == "J_1026_m684":
            # Outbound diverges westbound before turning. Inbound merges eastbound after the crossing.
            rail_approach(jid, "NorthInbound", (1026, -713), 14, "TramB")
            rail_approach(jid, "NorthOutbound", (1070, -692), 18, "TramA")
        if jid == "J_1026_m1170":
            # The northern branch shares part of Wharf. Find entry into the road
            # envelope on the actual ordered rail path, including the return half of the balloon.
            street, profile = MOTOR["Wharf"]
            width = WIDTH[profile][0]
            combined = LineString(
                track["NorthOutbound"]["points"]
                + track["NorthBalloon"]["points"][1:]
                + track["NorthInbound"]["points"][1:]
            )
            share = combined.intersection(street.buffer(width / 2 + 4.8))
            regions = list(getattr(share, "geoms", [share]))
            entries = sorted(
                (
                    min(
                        combined.project(Point(g.coords[0])),
                        combined.project(Point(g.coords[-1])),
                    ),
                    g,
                )
                for g in regions
            )
            assert (
                len(entries) == 2
            ), "Inspect the two directional entrances to the shared waterfront"
            for (station, _), key in zip(entries, ["NorthOutGate", "NorthBackGate"]):
                rail_approach(
                    jid,
                    key,
                    combined.interpolate(station).coords[0],
                    22,
                    "TramA",
                    combined,
                )
            end_s = max(street.project(Point(p)) for g in regions for p in g.coords)
            p, u, n = at("Wharf", end_s + 24, -1)
            low, high = 0.40, width / 2 - 0.45
            a, b = move(p, n, low), move(p, n, high)
            stripe(a, b, 0.62, "StopLine")
            gate = jid + "_EastGate"
            control = next(v["group"] for v in lines if v["id"] == jid + "_4")
            center = move(p, n, (low + high) / 2)
            where = move(p, n, width / 2 + 1.8)
            lines.append(
                dict(
                    id=gate,
                    junction=jid,
                    group=control,
                    at=xy(center),
                    u=xy(u),
                    width=round(high - low + 0.70, 3),
                    street=NAMES["Wharf"],
                    mode="Road",
                    monitored=True,
                )
            )
            head(jid, "Vehicle" + control, where, u, "Vehicle", gate)
            cameras.append(
                dict(id=gate, at=xy(where), u=xy(u), kind="Red", junction=jid)
            )
            gate_paint = [*xy(a), *xy(b), 0.62, "StopLine"]
        if jid == "J_m1976_m684":
            rail_approach(jid, "WestReturn", (-1976, -677), 28, "TramA")
        if jid == "J_2432_m684":
            rail_approach(jid, "WorksInbound", (2432, -691), 28, "TramA")
    # Preserve the original street crossings outside regulated approaches, including platforms.
    oldcross = {}
    for r in base["zebras"]:
        a, b = r[:2], r[2:4]
        c = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        if any(s and math.dist(c, pos) < 92 for pos, _, _, s in nodes):
            continue
        stripe(a, b, r[4], "Crosswalk")
        name = min(MOTOR, key=lambda st: MOTOR[st][0].distance(Point(c)))
        line, pr = MOTOR[name]
        dist = line.project(Point(c))
        bin_ = (name, round(dist / 10))
        oldcross[bin_] = dist
    for (name, _), k in oldcross.items():
        p, u, n = at(name, k)
        width = WIDTH[MOTOR[name][1]][0]
        if any(math.dist(p, q) < 15 for q in crossings):
            continue
        crossings.append(p)
        for v in [-1, 1]:
            sign(
                "Cross",
                move(move(p, n, v * (width / 2 + 2)), u, -v * 6),
                [v * u[0], v * u[1]],
            )
    # Road medians, dashes and lane separation share one paint layer.
    for st, (line, pr) in MOTOR.items():
        if st.startswith("Stage1_") or pr in ("YD", "YD2"):
            continue
        w = WIDTH[pr][0]
        js = [
            (
                line.project(Point(pos)),
                max([WIDTH[MOTOR[s][1]][0] / 2 for s in ids if s != st] + [0]) + 12,
            )
            for pos, ids, _, _ in nodes
            if st in ids
        ]
        separations = [(0, False)]
        if pr in ("R4", "HW"):
            separations = [(-0.55, True), (0.55, True), (-w / 4, False), (w / 4, False)]
        if pr == "T6":
            separations = [(-31, False), (31, False)]
        for offset, permanent in separations:
            for k in range(0, math.ceil(line.length), 8):
                end = min(line.length, k + 8)
                if end - k < 0.2:
                    continue
                mid = (k + end) / 2
                if any(abs(mid - j) < r + 4 for j, r in js):
                    continue
                solid = permanent or any(abs(mid - j) < r + 45 for j, r in js)
                if not solid and (k // 8) % 3 != 1:
                    continue
                if pr == "HW" and -2471 < line.interpolate(mid).y < -1219:
                    continue
                a, u, n = at(st, k)
                b, v, m = at(st, end)
                stripe(
                    move(a, n, offset),
                    move(b, m, offset),
                    0.36,
                    "CenterSolid" if solid else "LaneDash",
                )
    # All six parking bays and all painted parking spaces of the source survey.
    for r in base["marks"]:
        if r[4] < 0.3:
            stripe(r[:2], r[2:4], r[4], "Parking")
    for st, d, k in [
        ("Theatre", 1, 105),
        ("GardenRing", -1, 435),
        ("SchoolStreet", 1, 390),
        ("Housing", -1, 325),
        ("OldMarket", 1, 110),
        ("Workshops", 1, 450),
    ]:
        p, u, n = at(st, k, d)
        w = WIDTH[MOTOR[st][1]][0]
        sign("Parking", move(move(p, n, w / 2 + 16), u, -34), u)
    for st in ["Bus", "Trolley", "Minibus"]:
        for stop in routes[st]["stops"]:
            near = min(
                base["shelters"], key=lambda v: math.dist(v[:2], stop["position"])
            )
            x, z, nx, nz = near
            n = (nx, nz)
            u = (nz, -nx)
            p = move((x, z), n, -9)
            if all(
                math.dist(s["at"], (x, z)) > 22 for s in signs if s["kind"] == "StopBus"
            ):
                sign("StopBus", move(move((x, z), u, 9), n, -3), u, stop["label"])
                for i in range(8):
                    a = move(move(p, u, -20 + 5 * i), n, -(i % 2) * 4)
                    b = move(move(p, u, -15 + 5 * i), n, -((i + 1) % 2) * 4)
                    stripe(a, b, 0.48, "BusBay")
    # Pavement-side stops added by the sixteen-line public timetable.
    transit = json.loads((HERE / "transit-network.json").read_text())
    new_bays = []
    for stop in transit["stops"].values():
        if stop["rail"] or any(
            math.dist(stop["at"], s[:2]) < 22 for s in base["shelters"]
        ):
            continue
        road = stop["road"]
        u = unit((0, 0), stop["dir"])
        n = (-u[1], u[0])
        if any(math.dist(road, old) < 20 for old in new_bays):
            continue
        new_bays.append(road)
        lateral = min(3, max(0, math.dist(road, stop["at"]) - 3))
        p = move(road, n, lateral)
        for i in range(8):
            a = move(move(p, u, -20 + 5 * i), n, -(i % 2) * 2.6)
            b = move(move(p, u, -15 + 5 * i), n, -((i + 1) % 2) * 2.6)
            stripe(a, b, 0.48, "BusBay")
    for kind, values in DIST["spec"]["spaces"].items():
        for x, z, yaw in values:
            if kind == "Work":
                continue  # the owner's existing marked Dudo parking
            a = math.radians(yaw)
            u = (math.sin(a), -math.cos(a))
            n = (-u[1], u[0])
            for d in [-1, 1]:
                p = move((x, z), n, d * 4.5)
                stripe(move(p, u, -8), move(p, u, 8), 0.30, "Parking")
            p = move((x, z), u, 8)
            stripe(move(p, n, -4.5), move(p, n, 4.5), 0.32, "Parking")
            sign("Parking", move(move((x, z), n, 7.7), u, 10), u)
    # Fuel's separated, pre-marked through access.
    for i, r in enumerate(env["guides"][:2]):
        a, b = r[:2], r[2:4]
        u = unit(a, b)
        n = (-u[1], u[0])
        p = move(b, n, 9.5)
        sign("OneWay" if i == 0 else "NoEntry", p, u)
    # Monitoring lines, their neutral camera housings and advance warning.
    locations = [
        ("TramAvenue", 660, 1),
        ("TramAvenue", 2980, -1),
        ("GardenRing", 690, 1),
        ("GardenRing", 2820, -1),
        ("Exchange", 1910, 1),
        ("SchoolStreet", 285, 1),
        ("SchoolStreet", 626, -1),
        ("RiversideHighway", 350, 1),
        ("RiversideHighway", 785, -1),
        ("Foundry", 875, 1),
        ("StationLink", 985, -1),
        ("SouthBank", 1760, 1),
        ("LilacYard", 94, 1),
    ]
    for i, (st, k, d) in enumerate(locations):
        line, pr = MOTOR[st]
        w = WIDTH[pr][0]
        p, u, n = at(st, k, d)
        low = 19 if pr == "T6" else 0
        where = move(p, n, w / 2 + 1.65)
        center = move(p, n, (w / 2 + low) / 2)
        equipment_id = f"Speed{i+1:02d}"
        speeds.append(
            dict(
                id=equipment_id,
                at=xy(center),
                u=xy(u),
                width=w / 2 - low,
                street=NAMES[st],
                limit=limit(st),
            )
        )
        cameras.append(dict(id=equipment_id, at=xy(where), u=xy(u), kind="Speed"))
        for ahead, kind in [(43, "Photo"), (68, "Limit" + str(limit(st)))]:
            k0 = max(3, min(line.length - 3, k - ahead * d))
            a, v, nn = at(st, k0, d)
            sign(kind, move(a, nn, w / 2 + 2.4), v)
    for st, k, d, title in [
        ("TramAvenue", 560, 1, "Вокзал  →"),
        ("TramAvenue", 2900, 1, "Депо  ↑"),
        ("GardenRing", 1520, 1, "Центр  ←"),
        ("Exchange", 175, -1, "Заречье  ↑"),
        ("RiversideHighway", 1120, -1, "Центр  ↑"),
    ]:
        p, u, n = at(st, k, d)
        sign("Direction", move(p, n, WIDTH[MOTOR[st][1]][0] / 2 + 4), u, title)
    # Add advance photo warning to each monitored approach. Enforce the local limit at a zone entrance.
    for row in lines:
        if not row["monitored"]:
            continue
        st = next(st for st in MOTOR if NAMES[st] == row["street"])
        line, pr = MOTOR[st]
        k = line.project(Point(row["at"]))
        ori = at(st, k)[1]
        d = 1 if sum(x * y for x, y in zip(ori, row["u"])) > 0 else -1
        p, u, n = at(st, k - d * 58, d)
        sign("Photo", move(p, n, WIDTH[pr][0] / 2 + 2.4), u)
        if row["id"] == "J_1026_m1170_EastGate":
            signs[-1]["equipment"] = row["id"]
    for st, (line, pr) in MOTOR.items():
        if st.startswith("Stage1_") or pr in ("YD", "YD2"):
            continue
        for d, k in [(1, 83), (-1, line.length - 83)]:
            p, u, n = at(st, k, d)
            sign("Limit" + str(limit(st)), move(p, n, WIDTH[pr][0] / 2 + 1.7), u)
    # Keep painted glyphs entirely on drivable pavement. Where two markings meet, cut
    # the lower-priority stroke; this avoids any second coplanar face at a crossing.
    ownerRoads = union_all(
        [
            r.buffer(12.02, cap_style="flat")
            for name, (r, _) in MOTOR.items()
            if name.startswith("Stage1_")
        ]
    )
    valid = union_all(
        [asphalt, ownerRoads, LineString([(1026, -2470), (1026, -1220)]).buffer(31)]
    )
    valid = valid.buffer(0.025)
    priority = {
        "StopLine": 0,
        "Crosswalk": 1,
        "Parking": 2,
        "BusBay": 3,
        "Arrow": 4,
        "CenterSolid": 5,
        "LaneDash": 6,
    }
    paint.sort(key=lambda r: priority[r[5]])
    accepted = []
    buckets = defaultdict(list)

    def cells_for(poly):
        x0, z0, x1, z1 = poly.bounds
        return [
            (x, z)
            for x in range(math.floor(x0 / 24), math.floor(x1 / 24) + 1)
            for z in range(math.floor(z0 / 24), math.floor(z1 / 24) + 1)
        ]

    for ring in json.loads((HERE / "preserved-markings.json").read_text()):
        poly = Polygon(ring)
        for cell in cells_for(poly):
            buckets[cell].append(poly)
    validParking = valid.buffer(-0.2)

    for row in paint:
        a, b, w, kind = row[:2], row[2:4], row[4], row[5]
        line = LineString([a, b])
        poly = line.buffer(w * 0.5, cap_style="flat")
        if kind == "Parking":
            clipped = line.intersection(validParking)
            if clipped.geom_type != "LineString" or clipped.length < 2:
                continue
            line = clipped
            poly = line.buffer(w / 2, cap_style="flat")
        if not valid.covers(poly):
            continue
        x0, z0, x1, z1 = poly.bounds
        cells = [
            (x, z)
            for x in range(math.floor(x0 / 24), math.floor(x1 / 24) + 1)
            for z in range(math.floor(z0 / 24), math.floor(z1 / 24) + 1)
        ]
        blockers = list(
            {
                id(p): p
                for c in cells
                for p in buckets[c]
                if p.intersection(poly).area > 0.003
            }.values()
        )
        free = (
            line.difference(union_all(blockers).buffer(w / 2 + 0.035))
            if blockers
            else line
        )
        for piece in getattr(free, "geoms", [free]):
            if piece.geom_type != "LineString" or piece.length < 0.22:
                continue
            seg = [*xy(piece.coords[0]), *xy(piece.coords[-1]), w, kind]
            accepted.append(seg)
            poly2 = piece.buffer(w / 2, cap_style="flat")
            for cell in cells:
                buckets[cell].append(poly2)
    # Coalesce collinear solid segments without bridging painted clearances.
    merged = []
    ends = {}
    for r in accepted:
        if r[-1] == "CenterSolid":
            u = unit(r[:2], r[2:4])
            slope = tuple(round(v, 5) for v in u)
            join = (*r[:2], slope)
            prior = ends.pop(join, None)
            if prior is not None:
                merged[prior][2:4] = r[2:4]
                ends[(*r[2:4], slope)] = prior
                continue
            ends[(*r[2:4], slope)] = len(merged)
        merged.append(r)
    accepted = merged
    return dict(
        waterfront=dict(gate="J_1026_m1170_EastGate", paint=gate_paint),
        junctions=junction_data,
        lines=lines,
        speeds=speeds,
        cameras=cameras,
        heads=points,
        signs=signs,
        paint=accepted,
    )


if __name__ == "__main__" and "--nodes" not in sys.argv:
    result = geom()
    dest = HERE / "order.json"
    result["version"] = hashlib.sha256(
        json.dumps(result, sort_keys=True).encode()
    ).hexdigest()[:15]
    dest.write_text(
        json.dumps(result, ensure_ascii=False, separators=(",", ":")) + "\n"
    )
    print({key: len(v) for key, v in result.items()})
