"""Fit the new R32–R42 wheel sweeps to the as-built Studio pavement survey.

Input is the native triangle/rectangle footprints and the measured swept corners.
The former includes only surfaces near the twelve junctions. Baked output uses
the same studio axes as transit-network.json and the visible road.
"""
import argparse
import hashlib
import json
from pathlib import Path

from shapely import constrained_delaunay_triangles, set_precision, union_all
from shapely.geometry import Polygon, box

HERE = Path(__file__).resolve().parent


def polygons(geometry):
    if geometry.geom_type == "Polygon":
        return [] if geometry.is_empty else [geometry]
    return [p for g in getattr(geometry, "geoms", []) for p in polygons(g)]


def triangles(geom):
    result = []
    for shape in polygons(set_precision(geom, 0.001)):
        if shape.area < 0.012:
            continue
        for tri in constrained_delaunay_triangles(shape).geoms:
            coords = list(tri.exterior.coords)[:3]
            lengths = [sum((p - q) ** 2 for p, q in zip(a, b)) ** 0.5
                       for a, b in zip(coords, coords[1:] + coords[:1])]
            # Native wedge dimensions are clamped at 0.001 stud.
            if tri.area > 0.0006 and 2 * tri.area / max(lengths) > 0.002:
                result.append([[round(x, 3), round(z, 3)] for x, z in coords])
    return result


def build(base, sites):
    asphalt = union_all([Polygon(r["poly"]) for r in base if r["kind"] == "Asphalt"], grid_size=0.001)
    sidewalks = [r for r in base if r["kind"] == "Sidewalk"]
    walk = union_all([Polygon(r["poly"]) for r in sidewalks], grid_size=0.001)
    hard = asphalt.union(walk)
    patches, locations = [], []
    for row in sites:
        requested = union_all([Polygon(v) for v in row["contours"]])
        desired = requested.buffer(0.3, quad_segs=2).simplify(0.10)
        # Smooth only the outside of this inside kerb, keeping the original
        # road, its other corners and all lane markings unchanged.
        joined = asphalt.union(desired)
        joined = joined.buffer(1.9, quad_segs=4).buffer(-1.9, quad_segs=4)
        addition = joined.intersection(desired.buffer(2.5)).difference(asphalt)
        addition = union_all([g for g in polygons(addition) if g.area > 0.15], grid_size=0.001)
        patches.append(addition)
        locations.append(row["junction"])
    patch = union_all(patches, grid_size=0.001)
    # Retain a 5.5 stud continuous walk outside the new kerb. Add paving only
    # where the surveyed road/sidewalk and the new carriageway leave bare land.
    extra_walk = patch.buffer(5.5, quad_segs=4).difference(hard.union(patch))
    extra_walk = union_all([g for g in polygons(extra_walk) if g.area > 0.08], grid_size=0.001)
    cuts = []
    for r in sidewalks:
        old = Polygon(r["poly"])
        if old.intersection(patch).area < 0.003:
            continue
        pieces = triangles(old.difference(patch))
        cuts.append({"cf": r["cf"], "size": r["size"], "class": r["class"], "faces": pieces})
    product = {"centres": locations, "asphalt": triangles(patch), "sidewalk": triangles(extra_walk), "cuts": cuts}
    a = union_all([Polygon(f) for f in product["asphalt"]], grid_size=0.001)
    w = union_all([Polygon(f) for f in product["sidewalk"]], grid_size=0.001)
    assert a.intersection(asphalt).area < 0.15
    assert w.intersection(hard.union(a)).area < 0.15
    assert abs(a.area - patch.area) < 0.23
    product["version"] = hashlib.sha256(json.dumps(product, sort_keys=True).encode()).hexdigest()[:16]
    return product


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--survey", type=Path, default=HERE / "curb-survey.json")
    parser.add_argument("--sweeps", type=Path, default=HERE / "turn-wheel-sweeps.json")
    parser.add_argument("--out", type=Path, default=HERE / "turn-curbs.json")
    args = parser.parse_args()
    source = json.loads(args.survey.read_text())
    sweeps = json.loads(args.sweeps.read_text())
    main = [r for r in sweeps if r["junction"] != [1158,94]]
    bank = [r for r in sweeps if r["junction"] == [1158,94]]
    def subset(rows):
        shapes = union_all([Polygon(v) for r in rows for v in r["contours"]]).buffer(13)
        return [r for r in source if shapes.intersects(Polygon(r["poly"]))]
    base = subset(main)
    data = build(base, main)
    if bank:
        extension = build(subset(bank), bank)
        extension["layer"] = "ExchangeTurnCorner"
        args.out.with_name("turn-curbs-bank.json").write_text(json.dumps(extension,separators=(",",":")) + "\n")
    # Select only entire dry ground cells beneath existing or extended pavement.
    existing = union_all([Polygon(r["poly"]) for r in base]+[Polygon(p) for p in data["asphalt"]+data["sidewalk"]],grid_size=.001)
    apron = union_all([Polygon(p) for p in data["asphalt"]+data["sidewalk"]]).buffer(4.1)
    spans = []
    for z in range(1376,1444,4):
        left = None
        for x in range(-1480,-1384,4):
            cell = box(x,z,x+4,z+4)
            keep = apron.intersects(cell) and existing.covers(cell)
            if keep and left is None: left=x
            if not keep and left is not None: spans.append([z,left,x]); left=None
    # Ten border voxels verified by the native overlap audit: each touches the
    # public pavement, contains no authored prop and clears the house foundation.
    spans.extend([[1388,-1444,-1440], [1392,-1444,-1440], [1388,-1440,-1436],
                  [1392,-1440,-1436], [1396,-1440,-1436], [1392,-1436,-1432],
                  [1396,-1432,-1428], [1396,-1428,-1424], [1392,-1408,-1404],
                  [1392,-1404,-1400]])
    args.out.with_name("turn-bed.json").write_text(json.dumps(spans,separators=(",",":")) + "\n")
    args.out.write_text(json.dumps(data, separators=(",", ":")) + "\n")
    print(len(data["centres"]), "junctions,", len(data["cuts"]), "cut sidewalk parts,",
          len(data["asphalt"]), "asphalt triangles,", len(data["sidewalk"]), "additional sidewalk triangles")
