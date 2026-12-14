"""Compare a GeometryAudit.snapshot JSON export with the palette and local Terrain."""

import argparse
import json
import math
from collections import defaultdict
from pathlib import Path

import numpy as np
from shapely.geometry import MultiPoint
from shapely.ops import unary_union
from shapely.strtree import STRtree


def pose(part):
    values = part[3]
    return np.array(values[:3]), np.array(values[3:]).reshape(3, 3)


def footprint(parts):
    polys = []
    signs = np.array([(a, b, c) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)])
    for p in parts:
        center, rotation = pose(p)
        corners = center + (signs * np.array(p[2]) * 0.5) @ rotation.T
        polys.append(MultiPoint(corners[:, [0, 2]]).convex_hull)
    return unary_union(polys) if polys else None


def comparisons(row, source):
    original = defaultdict(list)
    for part in source["parts"]:
        original[tuple(part[:2])].append(part)
    matched = [
        (p, original[tuple(p[:2])])
        for p in row["parts"]
        if not p[4] and tuple(p[:2]) in original
    ]
    if not matched:
        return [], [], 0
    # Test the most common rigid transform, rather than assuming a particular wall is intact.
    scale = row["scale"] / source["scale"]
    candidates = []
    for p, refs in matched:
        if len(refs) != 1:
            continue
        p0, r0 = pose(p)
        b0, br = pose(refs[0])
        rot = r0 @ br.T
        t = p0 - scale * (rot @ b0)
        candidates.append((rot, t))
    if not candidates:
        return [], [p[0] for p, _ in matched], 0

    def err(p, q, rot, t):
        a, b = pose(p)
        c, d = pose(q)
        pos = float(np.linalg.norm(a - (scale * (rot @ c) + t)))
        cosine = np.clip((np.trace(b.T @ rot @ d) - 1) * 0.5, -1, 1)
        angle = math.degrees(math.acos(cosine))
        size = float(np.max(np.abs(np.array(p[2]) - scale * np.array(q[2]))))
        return max(pos / 0.12, angle / 0.35, size / 0.12), pos, angle, size

    best = None
    for rot, t in candidates:
        delta = [(p[0], min(err(p, q, rot, t) for q in refs)) for p, refs in matched]
        bad = [(name, [round(z, 3) for z in e[1:]]) for name, e in delta if e[0] > 1]
        ranking = (len(bad), sum(min(v[0], 100) for _, v in delta))
        if best is None or ranking < best[0]:
            best = (ranking, bad)
        if not bad:
            break
    return best[1], [], len(matched)


def survey(data):
    if (
        not data["buildings"]
        or not isinstance(data["sources"], dict)
        or not data["sources"]
    ):
        raise ValueError("Нужен снимок города из Edit с исходниками Workspace.Palette")
    rows = data["buildings"]
    result = dict(
        buildings=len(rows),
        props=len(data["props"]),
        compared=0,
        comparedParts=0,
        missingSource=[],
        orientation=[],
        ambiguous=[],
        floatOrBuried=[],
        footprintCandidates=[],
        looseNamedMeshes=data["orphanParts"],
    )
    fps, models = [], []
    for row in rows:
        src = data["sources"].get(row.get("source"))
        if src:
            errors, ambiguous, n = comparisons(row, src)
            if n:
                result["compared"] += 1
                result["comparedParts"] += n
            if not n and not ambiguous:
                result["missingSource"].append(row["path"])
            if errors:
                result["orientation"].append([row["path"], errors])
            if ambiguous:
                result["ambiguous"].append([row["path"], ambiguous])
        elif not row["protected"]:
            result["missingSource"].append(row["path"])
        parts = row["parts"]
        if src:
            ids = {tuple(p[:2]) for p in src["parts"]}
            parts = [p for p in parts if tuple(p[:2]) in ids and not p[4]]
        fp = footprint(parts)
        if fp is not None and not fp.is_empty:
            fps.append(fp)
            models.append(row)
    for row in rows + data["props"]:
        ds = [a - b for a, b, _ in row["ground"]]
        # A model on a grade only needs to meet that grade somewhere on its base.
        if not ds or min(ds) > 1 or max(ds) < -1:
            result["floatOrBuried"].append([row["path"], [round(x, 2) for x in ds]])
    tree = STRtree(fps)
    for i, fp in enumerate(fps):
        for j in tree.query(fp, predicate="intersects"):
            if j <= i:
                continue
            area = fp.intersection(fps[j]).area
            if area > 0.1:
                result["footprintCandidates"].append(
                    [models[i]["path"], models[j]["path"], round(area, 2)]
                )
    return result


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("scene", type=Path)
    cli.add_argument("output", type=Path)
    args = cli.parse_args()
    report = survey(json.loads(args.scene.read_text()))
    args.output.write_text(json.dumps(report, ensure_ascii=False, indent=2))
    print(
        {
            key: len(value) if isinstance(value, list) else value
            for key, value in report.items()
        }
    )
    if any(value for value in report.values() if isinstance(value, list)):
        raise SystemExit(1)
