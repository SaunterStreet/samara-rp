"""Blender background script. Inspect disconnected window-, frame- and wire-sized geometry.

Usage: blender -b -P scripts/qa/city_facade_islands.py -- scene.json meshdata results.json
Meshdata files are read-only exports of actual Roblox render vertices, normalised to part bounds.
"""

import json
import math
import struct
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np
from mathutils.bvhtree import BVHTree


def get_arrays(parts, local):
    vert, face, names, unavailable = [], [], [], []
    count = 0
    origin = np.array(parts[0][3][:3])
    for p in parts:
        file = local / (p[1].split("/")[-1] + ".geom")
        if not file.exists():
            unavailable.append(p[0])
            continue
        blob = file.read_bytes()
        nv, nf = struct.unpack_from("<II", blob)
        vs = np.frombuffer(blob, "<f4", nv * 3, 8).reshape(-1, 3)
        fs = np.frombuffer(blob, "<u4", nf * 3, 8 + 12 * nv).reshape(-1, 3)
        rotation = np.array(p[3][3:]).reshape(3, 3)
        vert.append((vs * p[2]) @ rotation.T + (np.array(p[3][:3]) - origin))
        face.append(fs + count)
        names.extend([p[0]] * nf)
        count += nv
    if not vert:
        return None, None, None, unavailable
    vertices, inverse = np.unique(
        np.round(np.concatenate(vert), 3), axis=0, return_inverse=True
    )
    return vertices, inverse[np.concatenate(face)], names, unavailable


def connected(triangles, n):
    parent = list(range(n))

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for a, b, c in triangles.tolist():
        ra = root(a)
        parent[root(b)] = ra
        parent[root(c)] = ra
    bags = defaultdict(list)
    for i, a in enumerate(triangles[:, 0]):
        bags[root(int(a))].append(i)
    return bags.values()


def inspect(parts, mesh_dir, gap):
    v, tri, names, missing = get_arrays(parts, mesh_dir)
    if missing or tri is None:
        return {"missing": missing}
    polys = list(connected(tri, len(v)))
    base = v[:, 1].min()
    groups = []
    for faces in polys:
        vi = np.unique(tri[faces])
        pts = v[vi]
        low, hi = pts.min(axis=0), pts.max(axis=0)
        groups.append({"faces": faces, "vi": vi, "low": low, "hi": hi})
    frontier = [g for g in groups if g["low"][1] <= base + gap]
    remaining = [g for g in groups if g["low"][1] > base + gap]
    verts_list = v.tolist()
    while frontier and remaining:
        indices = [i for g in frontier for i in g["faces"]]
        tree = BVHTree.FromPolygons(
            verts_list, tri[indices].tolist(), all_triangles=True
        )
        next_wave, leftovers = [], []
        for g in remaining:
            points = v[g["vi"]]
            # Test vertices and triangle centroids. The exact BVH intersection
            # also catches long strips crossing the wall without a shared vertex.
            touches = any(tree.find_nearest(p, gap)[0] is not None for p in points)
            if not touches:
                faces = tri[g["faces"]]
                touches = any(
                    tree.find_nearest(p, gap)[0] is not None
                    for p in v[faces].mean(axis=1)
                )
            if not touches and len(g["faces"]) > 1:
                if "tree" not in g:
                    faces = tri[g["faces"]]
                    local_idx = np.searchsorted(g["vi"], faces)
                    g["tree"] = BVHTree.FromPolygons(
                        points.tolist(), local_idx.tolist(), all_triangles=True
                    )
                touches = bool(tree.overlap(g["tree"]))
            (next_wave if touches else leftovers).append(g)
        frontier, remaining = next_wave, leftovers
    # A window can belong to an upper storey with a separated foundation, or
    # be recessed behind an opening. Check the actual structural envelope
    # before labelling a disconnected export island as loose above the lawn.
    unanchored_ids = {id(g) for g in remaining}
    connected_faces = [
        i for g in groups if id(g) not in unanchored_ids for i in g["faces"]
    ]
    shell = BVHTree.FromPolygons(
        verts_list, tri[connected_faces].tolist(), all_triangles=True
    )
    candidates, embedded = [], []
    for g in remaining:
        dx, dy, dz = g["hi"] - g["low"]
        dims = sorted([dx, dy, dz])
        pnames = sorted({names[i] for i in g["faces"]})
        called = any(
            any(
                w in p.lower()
                for w in ("frame", "window", "wire", "cable", "окно", "рам")
            )
            for p in pnames
        )
        # Width in X/Z can be large on a turned facade. PCA tests minimum thickness
        # independently of world orientation, including diagonal cable runs.
        points = v[g["vi"]]
        center = points.mean(axis=0)
        _, _, axes = np.linalg.svd(points - center, full_matrices=False)
        projection = (points - center) @ axes.T
        a, b, c = (
            sorted(np.ptp(projection, axis=0))
            if projection.shape[1] == 3
            else (0, 0, dims[-1])
        )
        sheet = 1.3 <= b <= 28 and 1.8 <= c <= 45 and a < 1.05 and dy >= 1.4
        wire = c >= 2.2 and b <= 0.58 and a <= 0.32
        if called or sheet or wire:
            entry = {
                "parts": pnames,
                "triangles": len(g["faces"]),
                "center": np.round(center, 2).tolist(),
                "size": np.round([dx, dy, dz], 2).tolist(),
                "height": round(float(g["low"][1] - base), 2),
            }
            samples = [center, *points]
            closest = min(shell.find_nearest(pt)[3] for pt in samples)
            # Ray down AND up. A component projecting into open lawn lacks a
            # building surface in either direction. Test its centre and vertices
            # independently, to include cantilevered boards and window edges.
            projected = any(
                shell.ray_cast(pt, axis)[0] is not None
                for pt in samples
                for axis in ((0, 1, 0), (0, -1, 0))
            )
            entry.update(clearance=round(float(closest), 3), overBuilding=projected)
            if projected:
                embedded.append(entry)
            else:
                candidates.append(entry)
    return {
        "triangles": len(tri),
        "components": len(groups),
        "withoutSupport": len(remaining),
        "withinBuildingProjection": embedded,
        "candidates": candidates,
    }


def main():
    scene, mesh_dir, output = map(Path, sys.argv[sys.argv.index("--") + 1 :])
    data = json.loads(scene.read_text())
    groups = {}
    for row in data["buildings"]:
        source = data["sources"].get(row.get("source"))
        allowed = {(p[0], p[1]) for p in source["parts"]} if source else None
        parts = [
            p
            for p in row["parts"]
            if (allowed is None or (p[0], p[1]) in allowed) and not p[4]
        ]
        if not parts:
            continue
        key = (
            row.get("source") or row["path"],
            tuple(sorted((p[0], p[1]) for p in parts)),
        )
        group = groups.setdefault(key, {"models": [], "scale": -1})
        group["models"].append(row["path"])
        if row["scale"] > group["scale"]:
            group.update(scale=row["scale"], parts=parts)
    report = []
    packages = Path(__file__).resolve().parents[2] / "assets/import_ready/40_faithful"
    for (source, _), g in groups.items():
        result = inspect(g["parts"], mesh_dir, 0.55)
        # Flat sign artwork is intentionally offset from the wall. Confirm it
        # from the original material manifest rather than excluding an area.
        manifest = packages / (source.rsplit(".", 1)[-1] + ".roblox-materials.json")
        materials = json.loads(manifest.read_text()) if manifest.is_file() else {}
        potential = result.get("candidates", [])
        signs = [
            c
            for c in potential
            if c["clearance"] <= 1.25
            and all(
                materials.get(p, {}).get("source_material", "").startswith("Sign_")
                for p in c["parts"]
            )
        ]
        if "candidates" in result:
            result["signArtwork"] = signs
            result["candidates"] = [c for c in potential if c not in signs]
        report.append(
            {
                "source": source,
                "count": len(g["models"]),
                "models": g["models"],
                **result,
            }
        )
        print(
            source,
            len(g["models"]),
            len(result.get("candidates", [])),
            len(result.get("missing", [])),
            flush=True,
        )
    output.write_text(json.dumps(report, ensure_ascii=False, indent=1))
    if not groups or any(r.get("candidates") or "missing" in r for r in report):
        raise RuntimeError("Есть неподтверждённые компоненты фасада; см. отчёт")


main()
