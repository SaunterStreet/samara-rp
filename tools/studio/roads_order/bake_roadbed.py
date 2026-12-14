"""Mask the measured southern grass ridge with 4-stud cells inside existing pavement."""

import json
from pathlib import Path
from shapely import contains_xy, union_all
from shapely.geometry import Polygon, box
from bake_order import bake, NET, DIST

HERE = Path(__file__).resolve().parent


def build(sidewalks=False, edges=False):
    streets, _ = bake(NET, DIST)
    env = json.loads((HERE.parent / "city_fixes/environment.json").read_text())
    layers = streets["layers"]
    road = union_all(
        [Polygon(p) for p in layers["Asphalt"] + env["asphalt"]], grid_size=0.002
    )
    sealed = union_all(
        [road] + [Polygon(p) for p in layers["Sidewalk"] + env["sidewalk"]],
        grid_size=0.002,
    )
    sidewalk = union_all(
        [Polygon(p) for p in layers["Sidewalk"] + env["sidewalk"]], grid_size=0.002
    )
    if edges:
        # Only 4-stud columns intersecting a real outer edge. Studio further checks
        # for actual grass above the pavement and for a nearby grounded object.
        limits = box(-2464, 1336, 2660, 1664)
        from shapely import prepare

        exterior = sealed.boundary.intersection(limits)
        prepare(exterior)
        candidates = []
        for z in range(1336, 1664, 4):
            for x in range(-2464, 2660, 4):
                cell = box(x, z, x + 4, z + 4)
                if exterior.intersects(cell) and sealed.intersection(cell).area > 0.05:
                    candidates.append([x, z])
        return candidates
    target = sidewalk if sidewalks else road
    spans = []
    # The folded southern grade begins at Z=1336; the last streets end above Z=1650.
    for z in range(1336, 1664, 4):
        begin = None
        for x in range(-2464, 2660, 4):
            # At a boundary a column may be graded only if its entire footprint is
            # protected by existing asphalt or sidewalk. Unpaved parcels retain all voxels.
            keep = contains_xy(target, x + 2, z + 2) and sealed.covers(
                Polygon([(x, z), (x + 4, z), (x + 4, z + 4), (x, z + 4)])
            )
            if keep and begin is None:
                begin = x
            if not keep and begin is not None:
                spans.append([z, begin, x])
                begin = None
    return spans


if __name__ == "__main__":
    import sys

    sidewalks = "--sidewalks" in sys.argv
    edges = "--edges" in sys.argv
    spans = build(sidewalks, edges)
    (HERE / ("pavement-edge.json" if edges else "sidewalkbed.json" if sidewalks else "roadbed.json")).write_text(
        json.dumps(spans, separators=(",", ":")) + "\n"
    )
    if edges:
        print(len(spans), "boundary columns")
    else:
        print(len(spans), "runs,", sum((b - a) // 4 for _, a, b in spans), "paved cells")
