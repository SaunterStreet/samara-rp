"""Bake the actual street-width overlap at each junction from the city's road centre lines."""
import json
import math
import sys
from pathlib import Path

from shapely import LineString, union_all

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "roads_order"))
from bake_order import MOTOR, WIDTH, at, junctions


def strip(center, axis, width):
    return LineString([
        (center[0] + axis[0]*n, center[1] + axis[1]*n) for n in (-145, 145)
    ]).buffer(width/2, cap_style="flat")


def polygons():
    rows = []
    for xy, streets, arms, _ in junctions():
        if len(streets) < 2:
            continue
        overlaps = []
        for i, (street, sign, distance) in enumerate(arms):
            _, axis, _ = at(street, distance, sign)
            for other, d, s in arms[:i]:
                _, axis2, _ = at(other, s, d)
                if street == other or abs(sum(a*b for a,b in zip(axis, axis2))) > .83:
                    continue
                overlaps.append(strip(xy, axis, WIDTH[MOTOR[street][1]][0]).intersection(
                    strip(xy, axis2, WIDTH[MOTOR[other][1]][0])))
        if not overlaps:
            continue
        area = union_all(overlaps).simplify(.03, preserve_topology=True)
        assert area.geom_type == "Polygon" and area.is_valid
        coords = [[round(x,2), round(z,2)] for x,z in list(area.exterior.coords)[:-1]]
        rows.append(dict(x=xy[0], z=xy[1], points=coords))
    return rows


if __name__ == "__main__":
    dest = HERE / "junctions.json"
    output = json.dumps(polygons(), separators=(",", ":"), ensure_ascii=False) + "\n"
    if "--check" in sys.argv:
        assert dest.read_text() == output, "Rebake retention/junctions.json"
    else:
        dest.write_text(output)
    print("Street-width intersection polygons", len(json.loads(output)))
