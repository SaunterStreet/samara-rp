"""Bake one joined, solid road arrow per lane. Rectangles meet the arrowhead at a shared edge."""

from pathlib import Path
import json
from shapely.geometry import Polygon, LineString
from shapely import STRtree, union_all
from bake_order import geom

HERE = Path(__file__).resolve().parent


def build():
    glyphs = []
    layout = geom(glyphs)
    occupied = [
        LineString([r[:2], r[2:4]]).buffer(r[4] / 2, cap_style="flat")
        for r in layout["paint"]
        if r[-1] != "Arrow"
    ]
    occupied.extend(
        Polygon(r) for r in json.loads((HERE / "preserved-markings.json").read_text())
    )
    index = STRtree(occupied)
    result = []
    for name, center, u, left, straight, right in glyphs:
        n = (-u[1], u[0])
        cells = [
            [
                (-0.38, -4.5),
                (0.38, -4.5),
                (0.38, 2.1 if straight else 1.38),
                (-0.38, 2.1 if straight else 1.38),
            ]
        ]
        if straight:
            cells.append([(-1.35, 2.1), (1.35, 2.1), (0, 4.8)])
        for sign in ([-1] if left else []) + ([1] if right else []):
            cells.append(
                [
                    (sign * 0.38, 0.62),
                    (sign * 2.0, 0.62),
                    (sign * 2.0, 1.38),
                    (sign * 0.38, 1.38),
                ]
            )
            cells.append([(sign * 2.0, -0.23), (sign * 2.0, 2.23), (sign * 4.4, 1)])
        for adjust in [0, -2, 2, -4, 4, -7, 7, -10, 10]:
            mapped = [
                [
                    [
                        round(center[0] + (s + adjust) * u[0] + w * n[0], 4),
                        round(center[1] + (s + adjust) * u[1] + w * n[1], 4),
                    ]
                    for w, s in cell
                ]
                for cell in cells
            ]
            polys = [Polygon(p) for p in mapped]
            shape = union_all(polys, grid_size=0.001)
            if any(
                shape.intersection(occupied[i]).area > 0.004 for i in index.query(shape)
            ):
                continue
            result.append(dict(id=name, faces=mapped))
            break
        else:
            raise ValueError(name)
    return result


if __name__ == "__main__":
    glyphs = build()
    (HERE / "arrows.json").write_text(json.dumps(glyphs, separators=(",", ":")) + "\n")
    print(
        len(glyphs),
        "joined lane arrows,",
        sum(len(g["faces"]) for g in glyphs),
        "faces",
    )
