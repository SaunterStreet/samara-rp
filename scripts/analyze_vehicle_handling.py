#!/usr/bin/env python3
"""Recompute handling experiment results from immutable Studio MCP traces."""
import argparse
import csv
import gzip
import io
import json
import math
from pathlib import Path
from statistics import median

from analyze_vehicle_steering import analyze as analyze_keyboard


def norm(values):
    return math.sqrt(sum(v * v for v in values))


def p95(values):
    values = sorted(values)
    return values[min(len(values) - 1, int(len(values) * .95))] if values else None


def circle_radius(points):
    if len(points) < 5:
        return None
    mx, mz = (sum(p[j] for p in points) / len(points) for j in (0, 1))
    rows = [(x - mx, z - mz, 1) for x, z in points]
    targets = [-(x * x + z * z) for x, z, _ in rows]
    matrix = [[sum(r[i] * r[j] for r in rows) for j in range(3)]
              + [sum(r[i] * y for r, y in zip(rows, targets))] for i in range(3)]
    for col in range(3):
        pivot = max(range(col, 3), key=lambda i: abs(matrix[i][col]))
        matrix[col], matrix[pivot] = matrix[pivot], matrix[col]
        divisor = matrix[col][col]
        if abs(divisor) < 1e-10:
            return None
        matrix[col] = [v / divisor for v in matrix[col]]
        for row in range(3):
            if row != col:
                factor = matrix[row][col]
                matrix[row] = [a - factor * b for a, b in zip(matrix[row], matrix[col])]
    a, b, c = [matrix[i][3] for i in range(3)]
    return math.sqrt(max(0, (a * a + b * b) / 4 - c))


def keyboard_visible(case):
    initial = next(e for e in case["client"]["events"] if e[0] == "input" and e[2][:2] == ["PrototypeLeft", "Begin"])
    frames = case["client"]["frames"]
    before = next(f for f in reversed(frames) if f[0] < initial[1])
    outputs = {}
    for key, column in (("joint_c0_onset_ms", 10), ("actual_left_axis_onset_ms", 13)):
        found = next((f for f in frames if f[0] >= initial[1] and len(f) > column
                      and abs(f[column] - before[column]) > .1), None)
        outputs[key] = (found[0] - initial[1]) * 1000 if found else None
    return outputs


def analyze(case, kmh_factor):
    if "kmh" not in case:
        return {**analyze_keyboard(case), "visible_wheel": keyboard_visible(case)}
    physics = [e for e in case["server"]["events"] if e[0] == "physics"]
    phases = [e for e in case["client"]["events"] if e[0] == "scenarioInput"]
    derivatives = []
    contacts = 0
    for a, b in zip(physics, physics[1:]):
        da, db = a[2], b[2]
        dt = da[0]
        acceleration = [(db[10 + j] - da[10 + j]) / dt for j in range(3)]
        lateral = acceleration[0] * -db[20] + acceleration[2] * db[19]
        derivatives.append((b[1], (db[13] - da[13]) / dt, lateral))
        contacts += sum(x[1] != y[1] for x, y in zip(da[16], db[16]))
    phase_results = []
    for index, phase in enumerate(phases):
        begin = phase[1]
        end = phases[index + 1][1] if index + 1 < len(phases) else min(begin + case["plan"][index][0], physics[-1][1])
        portion = [p for p in physics if begin <= p[1] < end]
        steady = [p for p in portion if p[1] >= begin + (end - begin) * .65]
        if not steady:
            continue
        speeds = [norm(p[2][10:13]) for p in steady]
        yaw = [abs(p[2][13]) for p in steady]
        radii = [norm(p[2][10:13]) / abs(p[2][13]) for p in steady if abs(p[2][13]) > .01]
        derivative = [d for d in derivatives if begin <= d[0] < end]
        before = next((p for p in reversed(physics) if p[1] < begin), physics[0])
        sign = phase[2][1]
        first_angle = next((p for p in portion if sign and (p[2][4] - before[2][4]) * sign > .05), None)
        first_yaw = next((p for p in portion if first_angle and p[1] >= first_angle[1]
                          and (p[2][13] - before[2][13]) * -sign > .002), None)
        first_yaw_large = next((p for p in portion if first_angle and p[1] >= first_angle[1]
                                and (p[2][13] - before[2][13]) * -sign > .02), None)
        def latency(event):
            return (event[1] - begin) * 1000 if event else None
        pose = [f for f in case["server"]["frames"] if steady[0][1] <= f[0] <= steady[-1][1]]
        phase_results.append({
            "index": index + 1, "steer": sign,
            "mode": case["plan"][index][2] if len(case["plan"][index]) > 2 else "speed_hold",
            "duration_seconds": end - begin,
            "entry_kmh": norm(portion[0][2][10:13]) * kmh_factor if portion else None,
            "steady_kmh_min_median_max": [min(speeds) * kmh_factor, median(speeds) * kmh_factor, max(speeds) * kmh_factor],
            "central_angle_median": median(p[2][4] for p in steady),
            "left_tire_axis_median": median(next(w[3] for w in p[2][16] if w[0] == "FrontLeft") for p in steady),
            "right_tire_axis_median": median(next(w[3] for w in p[2][16] if w[0] == "FrontRight") for p in steady),
            "left_observed_part_axis_median": median(f[13] for f in pose) if pose and len(pose[0]) > 13 else None,
            "right_observed_part_axis_median": median(f[14] for f in pose) if pose and len(pose[0]) > 14 else None,
            "radius_speed_over_yaw_studs": median(radii) if radii else None,
            "radius_circle_fit_studs": circle_radius([(p[2][7], p[2][9]) for p in steady]) if radii else None,
            "yaw_median_rad_s": median(yaw),
            "yaw_acceleration_peak_rad_s2": max((abs(d[1]) for d in derivative), default=0),
            "yaw_acceleration_p95_rad_s2": p95([abs(d[1]) for d in derivative]),
            "lateral_acceleration_peak_studs_s2": max((abs(d[2]) for d in derivative), default=0),
            "angle_onset_ms": latency(first_angle), "yaw_onset_002_ms": latency(first_yaw),
            "yaw_onset_02_ms": latency(first_yaw_large),
        })
    brake = None
    start = next((i for i, p in enumerate(physics) if p[2][2] < -.8), None)
    if start is not None:
        stop = next((i for i in range(start, len(physics)) if norm(physics[i][2][10:13]) < 1), None)
        if stop is not None:
            segment = physics[start:stop + 1]
            brake = {"entry_kmh": norm(segment[0][2][10:13]) * kmh_factor,
                     "seconds": sum(p[2][0] for p in segment[:-1]),
                     "path_studs": sum(norm(b[2][7 + j] - a[2][7 + j] for j in range(3)) for a, b in zip(segment, segment[1:]))}
    return {"name": case["name"], "variant": case["sourceVariant"], "requested_kmh": case["kmh"],
            "physics_samples": len(physics), "contact_changes": contacts,
            "min_up_y": min(p[2][14] for p in physics), "phases": phase_results, "brake": brake}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    root = Path("docs/research")
    with gzip.open(root / "vehicle-handling-traces-2026-10-25.json.gz", "rt") as file:
        data = json.load(file)
    summary = {"metadata": data["metadata"], "cases": [analyze(c, data["metadata"]["kmh_per_stud_s"]) for c in data["cases"]], "route": data.get("route")}
    csv_buffer = io.StringIO(newline="")
    writer = csv.writer(csv_buffer, lineterminator="\n")
    writer.writerow(["case", "time", "dt_sim", "throttle", "steer", "angle", "x", "y", "z", "vx", "vy", "vz", "yaw", "up_y", "look_x", "look_z"])
    for case in data["cases"]:
        for kind, time, d in case["server"]["events"]:
            if kind == "physics":
                writer.writerow([case["name"], time, d[0], d[2], d[3], d[4], *d[7:15], *d[19:21]])
    outputs = {root / "vehicle-handling-2026-10-25.json": json.dumps(summary, ensure_ascii=False, indent=2) + "\n",
               root / "vehicle-handling-motion-2026-10-25.csv": csv_buffer.getvalue()}
    for path, value in outputs.items():
        encoded = value.encode("utf-8")
        if args.check:
            if not path.exists() or path.read_bytes() != encoded:
                raise SystemExit(f"Outdated {path}; run python3 scripts/analyze_vehicle_handling.py")
        else:
            path.write_bytes(encoded)
    print(f"{'Verified' if args.check else 'Analyzed'} {len(data['cases'])} handling cases")


if __name__ == "__main__":
    main()
