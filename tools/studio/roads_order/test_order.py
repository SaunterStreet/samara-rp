"""Validate the shipped traffic layout without running Roblox or regenerating it."""

import hashlib
import json
import math
from pathlib import Path
from collections import Counter, defaultdict

HERE = Path(__file__).resolve().parent


def load(name):
    return json.loads((HERE / name).read_text())


def distance(p, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = max(0, min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / (dx * dx + dz * dz)))
    return math.dist(p, (a[0] + t * dx, a[1] + t * dz))


def check():
    data = load("order.json")
    version = data.pop("version")
    assert (
        hashlib.sha256(json.dumps(data, sort_keys=True).encode()).hexdigest()[:15]
        == version
    )
    junctions = {r["id"]: r for r in data["junctions"]}
    cameras = {r["id"]: r for r in data["cameras"]}
    signal_heads = {h["equipment"] for h in data["heads"] if h.get("equipment")}
    road_lines = [r for r in data["lines"] if r["mode"] == "Road"]
    assert signal_heads == {r["id"] for r in road_lines}
    assert len(cameras) == len(road_lines) + len(data["speeds"])
    assert 10 <= len(data["speeds"]) <= 15
    signs = data["signs"]
    marks = defaultdict(list)
    for x, z, xx, zz, w, k in data["paint"]:
        assert w > 0 and math.dist((x, z), (xx, zz)) > 0.16
        marks[k].append(((x, z), (xx, zz)))

    def near_mark(kind, p):
        return min(distance(p, a, b) for a, b in marks[kind])

    for row in road_lines:
        assert row["monitored"] and cameras[row["id"]]["kind"] == "Red"
        assert near_mark("StopLine", row["at"]) < 0.80, (row, "paint")
        assert row["group"] in ("A", "B") and row["junction"] in junctions
    rails = [r for r in data["lines"] if r["mode"] == "Tram"]
    for row in rails:
        assert not row["monitored"] and row["width"] >= 5
        assert junctions[row["junction"]][
            {"TramA": "tramA", "TramB": "tramB"}[row["group"]]
        ]
    for jid in junctions:
        heads = [c for c in data["heads"] if c["id"] == jid]
        assert {r["kind"] for r in heads} >= {"Vehicle", "Pedestrian"}
    rail_junctions = {r["junction"] for r in rails}
    assert {
        "J_m1976_m684",
        "J_2432_m684",
        "J_1026_m684",
        "J_1026_m1170",
    } <= rail_junctions

    def ahead_sign(kind, at, u, limit):
        for r in signs:
            if r["kind"] != kind or sum(a * b for a, b in zip(r["u"], u)) < 0.80:
                continue
            d = [at[i] - r["at"][i] for i in range(2)]
            along = sum(a * b for a, b in zip(d, u))
            if 12 < along < limit and abs(d[1] * u[0] - d[0] * u[1]) < 30:
                return True
        return False

    assert {s["limit"] for s in data["speeds"]} == {20, 40, 60, 90}
    for row in data["speeds"]:
        assert cameras[row["id"]]["kind"] == "Speed"
        for k in ("Photo", "Limit" + str(row["limit"])):
            assert ahead_sign(k, row["at"], row["u"], 95), (row["id"], k)
    for row in road_lines:
        assert ahead_sign("Photo", row["at"], row["u"], 95), row["id"]
    transit = load("transit-network.json")
    for k, r in transit["stops"].items():
        if not r["rail"]:
            assert near_mark("BusBay", r["road"]) < 17, k
    parking = load("../city_v3/districts.json")["spec"]["spaces"]
    for kind, rows in parking.items():
        if kind != "Work":
            for x, z, yaw in rows:
                assert 3 < near_mark("Parking", (x, z)) < 5, (kind, x, z)
    assert {
        "Stop",
        "Yield",
        "Main",
        "Cross",
        "Parking",
        "StopBus",
        "NoEntry",
        "OneWay",
        "Residential",
        "ResidentialEnd",
        "Photo",
        "Direction",
    } <= {s["kind"] for s in signs}
    print(
        f"PASS {len(junctions)} intersections, {len(road_lines)} road and {len(rails)} rail approaches, {len(data['speeds'])} speed cameras, {len(transit['stops'])} stops."
    )
    return data


def paint_overlap(data):
    # Full geometric closure is optional for the lightweight runtime checkout. The
    # same Shapely environment as city_v3/bake_streets is used on asset builds.
    from shapely import STRtree
    from shapely.geometry import LineString, Polygon

    paint = [
        LineString([r[:2], r[2:4]]).buffer(r[4] / 2, cap_style="flat")
        for r in data["paint"]
    ]
    preserved = [Polygon(r) for r in load("preserved-markings.json")]
    shapes = paint + preserved
    tree = STRtree(shapes)
    for i, a in enumerate(paint):
        for j in tree.query(a):
            if j > i:
                assert a.intersection(shapes[j]).area < 0.006, (i, j)
    from shapely import union_all

    glyphs = load("arrows.json")
    assert len(glyphs) == len({r["id"] for r in glyphs})
    for glyph in glyphs:
        pieces = [Polygon(f) for f in glyph["faces"]]
        outline = union_all(pieces, grid_size=0.0001)
        assert outline.buffer(0.001).geom_type == "Polygon", glyph["id"]
        assert abs(sum(p.area for p in pieces) - outline.area) < 0.003
        for j in tree.query(outline):
            if j < len(paint) and data["paint"][j][-1] == "Arrow":
                continue
            assert outline.intersection(shapes[j]).area < 0.006, (glyph["id"], j)
    print(f"PASS {len(glyphs)} contiguous filled arrows with clear approach space.")
    print(
        f"PASS {len(paint)} paint rectangles against each other and {len(preserved)} existing markings."
    )


if __name__ == "__main__":
    import sys

    result = check()
    if "--geometry" in sys.argv:
        paint_overlap(result)
