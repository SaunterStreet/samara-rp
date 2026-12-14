#!/usr/bin/env python3
"""Recompute Goal #2B.1.2 measurements from the recorded Studio traces (stdlib only)."""

import argparse
import csv
import gzip
import io
import json
import math
import statistics
from pathlib import Path


def percentile(values, fraction):
    ordered = sorted(values)
    return ordered[min(len(ordered) - 1, int(len(ordered) * fraction))] if ordered else None


def median(values):
    return statistics.median(values) if values else None


def norm(values):
    return math.sqrt(sum(x * x for x in values))


def frame_metrics(frames, seconds):
    residuals = []
    for a, b in zip(frames, frames[1:]):
        dt = b[0] - a[0]
        residuals.append(norm(b[j + 2] - a[j + 2] - (a[j + 5] + b[j + 5]) * dt / 2 for j in range(3)))
    return {
        "render_or_postsim_hz": len(frames) / seconds,
        "position_residual_p95_studs": percentile(residuals, .95),
        "position_residual_max_studs": max(residuals, default=0),
    }


def analyze(case):
    local_kernel = case.get("localKernel", False)
    physics = [e for e in case["client" if local_kernel else "server"]["events"] if e[0] == "physics"]
    client_events = case["client"]["events"]
    sent = [e for e in client_events if e[0] == "send"]
    received = [e for e in case["server"]["events"] if e[0] == "receive" and e[2][3] == "Drive"]
    by_sequence = {e[2][0]: e for e in sent}
    delivery = [(e[1] - by_sequence[e[2][0]][1]) * 1000 for e in received if e[2][0] in by_sequence]
    gaps = [(b[1] - a[1]) * 1000 for a, b in zip(sent, sent[1:])]
    transitions = []
    for event in client_events:
        if event[0] != "input" or event[2][1] != "Begin" or event[2][0] not in ("PrototypeLeft", "PrototypeRight"):
            continue
        sign = 1 if event[2][0] == "PrototypeRight" else -1
        before = next((p for p in reversed(physics) if p[1] < event[1]), None)
        send = next((s for s in sent if s[1] >= event[1]), None)
        receive = next((r for r in received if send and r[2][0] == send[2][0]), None)
        changed = next((p for p in physics if before and p[1] >= event[1] and p[2][3] == sign and sign * (p[2][4] - before[2][4]) > .05), None)
        yaw = next((p for p in physics if changed and p[1] >= changed[1] and -sign * (p[2][13] - before[2][13]) > .02), None)
        zero = next((p for p in physics if changed and p[1] >= changed[1] and p[2][4] * sign >= 0), None)
        yaw_zero = next((p for p in physics if changed and p[1] >= changed[1] and p[2][13] * -sign > .02), None)
        # Only heading onset from a settled straight is unambiguous. Other rendered
        # transitions can contain delayed earlier commands, especially at 15 FPS.
        heading = None
        frames = case["client"]["frames"]
        frame_before = next((f for f in reversed(frames) if f[0] < event[1]), None)
        if not transitions and frame_before and len(frame_before) >= 13:
            initial_heading = math.atan2(frame_before[11], -frame_before[12])
            heading = next((f for f in frames if f[0] >= event[1] and sign * (math.atan2(f[11], -f[12]) - initial_heading) > math.radians(.1)), None)

        def latency(item, index=1):
            return (item[index] - event[1]) * 1000 if item else None

        transitions.append({
            "action": event[2][0], "input_time": event[1],
            "input_to_send_ms": latency(send), "input_to_receive_ms": latency(receive),
            "input_to_angle_ms": latency(changed), "input_to_yaw_delta_ms": latency(yaw),
            "input_to_steering_zero_ms": latency(zero), "input_to_yaw_sign_ms": latency(yaw_zero),
            "input_to_rendered_heading_ms": latency(heading, 0),
        })
    jumps, vertical_jumps, accelerations, jerks, residuals = [], [], [], [], []
    contacts = 0
    prior_acceleration = None
    for previous, current in zip(physics, physics[1:]):
        a, b = previous[2], current[2]
        fa = [sum(w[j + 4] for w in a[16]) for j in range(3)]
        fb = [sum(w[j + 4] for w in b[16]) for j in range(3)]
        jumps.append(norm((fb[j] - fa[j]) / b[15] for j in range(3)))
        vertical_jumps.append(abs(fb[1] - fa[1]) / b[15])
        contacts += sum(x[1] != y[1] for x, y in zip(a[16], b[16]))
        # PreSimulation state reflects the preceding engine step, not wall time.
        dt = a[0]
        acceleration = [(b[j + 10] - a[j + 10]) / dt for j in range(3)]
        accelerations.append(norm(acceleration))
        if prior_acceleration is not None:
            jerks.append(norm((acceleration[j] - prior_acceleration[j]) / dt for j in range(3)))
        prior_acceleration = acceleration
        residuals.append(norm(b[j + 7] - a[j + 7] - (a[j + 10] + b[j + 10]) * dt / 2 for j in range(3)))
    brake = None
    first_brake = next((i for i, p in enumerate(physics) if p[2][2] < 0), None)
    if first_brake is not None:
        initial = physics[first_brake]
        stopped = next((p for p in physics[first_brake:] if norm(p[2][10:13]) < 1), None)
        if stopped:
            segment = [p for p in physics[first_brake:] if p[1] <= stopped[1]]
            brake = {
                "initial_speed": norm(initial[2][10:13]),
                "seconds_to_below_1": sum(p[2][0] for p in segment[:-1]),
                "path_studs": sum(norm(b[2][j + 7] - a[2][j + 7] for j in range(3)) for a, b in zip(segment, segment[1:])),
            }
    return {
        "name": case["name"], "local_kernel": local_kernel, "physics_samples": len(physics),
        "send_interval_median_ms": median(gaps), "send_interval_p95_ms": percentile(gaps, .95),
        "send_average_hz": (len(sent) - 1) / (sent[-1][1] - sent[0][1]) if len(sent) > 1 else None,
        "delivery_estimate_median_ms": median(delivery), "delivery_estimate_p95_ms": percentile(delivery, .95),
        "physics_wall_hz": (len(physics) - 1) / (physics[-1][1] - physics[0][1]),
        "physics_dt_median_ms": median([p[2][0] * 1000 for p in physics]),
        "physics_dt_max_ms": max(p[2][0] * 1000 for p in physics),
        "force_step_over_mass_p95": percentile(jumps, .95), "force_step_over_mass_max": max(jumps),
        "vertical_force_step_over_mass_max": max(vertical_jumps),
        "acceleration_p95": percentile(accelerations, .95), "acceleration_max": max(accelerations),
        "jerk_p95": percentile(jerks, .95), "jerk_max": max(jerks),
        "simulation_position_residual_max": max(residuals),
        "contact_changes": contacts, "min_up_y": min(p[2][14] for p in physics),
        "max_yaw_rad_s": max(abs(p[2][13]) for p in physics),
        "driver": frame_metrics(case["client"]["frames"], case["client"]["seconds"]),
        "observer": frame_metrics(case["observer"]["frames"], case["observer"]["seconds"]) if "observer" in case else None,
        "brake": brake, "steering_transitions": transitions,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, default=Path("docs/research/vehicle-steering-traces-2026-10-24.json.gz"))
    parser.add_argument("--summary", type=Path, default=Path("docs/research/vehicle-steering-2026-10-24.json"))
    parser.add_argument("--csv", type=Path, default=Path("docs/research/vehicle-steering-motion-2026-10-24.csv"))
    parser.add_argument("--check", action="store_true", help="Verify saved outputs without rewriting")
    args = parser.parse_args()
    with gzip.open(args.input, "rt") as source:
        data = json.load(source)
    summary = {"schema": 1, "metadata": data["metadata"], "cases": [analyze(c) for c in data["cases"]], "route": data.get("route")}
    summary_output = json.dumps(summary, ensure_ascii=False, indent=2) + "\n"
    with io.StringIO(newline="") as target:
        writer = csv.writer(target, lineterminator="\n")
        writer.writerow(["case", "server_time", "dt_sim", "throttle", "steer_input", "steering_degrees", "x", "y", "z", "vx", "vy", "vz", "yaw", "up_y", "contacts", "force_x_per_mass", "force_y_per_mass", "force_z_per_mass"])
        for case in data["cases"]:
            for kind, time, d in case["client" if case.get("localKernel") else "server"]["events"]:
                if kind == "physics":
                    writer.writerow([case["name"], time, d[0], d[2], d[3], d[4], *d[7:15], sum(w[1] for w in d[16]), *[sum(w[j + 4] for w in d[16]) / d[15] for j in range(3)]])
        csv_output = target.getvalue()
    for path, output in ((args.summary, summary_output), (args.csv, csv_output)):
        encoded = output.encode("utf-8")
        if args.check:
            if not path.exists() or path.read_bytes() != encoded:
                raise SystemExit(f"Out of date: {path}; run python3 scripts/analyze_vehicle_steering.py")
        else:
            path.write_bytes(encoded)
    print(f"{'Verified' if args.check else 'Analyzed'} {len(data['cases'])} recorded cases; {args.summary} and {args.csv}")


if __name__ == "__main__":
    main()
