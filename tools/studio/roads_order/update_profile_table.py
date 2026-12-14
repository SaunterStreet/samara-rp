"""Update just the ten measured rows in docs/ROADS_TRAFFIC.md from two local Studio runs."""

import argparse
import json
import math
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
CAPTURES = ROOT / "build/road_order"
LABELS = {
    "Station": "Вокзал",
    "Historic": "Исторический центр",
    "Business": "Деловой район",
    "Residential": "Жилой район",
    "Embankment": "Набережная",
    "Workshop": "Учебный цех",
    "Intersection": "Трамвайный проспект × Биржевой проспект",
    "CabEast1": "Восточное депо, первый ракурс",
    "CabEast2": "Восточное депо, второй ракурс",
    "CabWest": "Западное разворотное кольцо",
}


def read_capture(path, device, viewport, quality, touch):
    records = json.loads(path.read_text())
    views = {}
    for record in records:
        if (
            record.get("device") != device
            or record.get("viewport") != viewport
            or record.get("screen") != ", ".join(map(str, viewport))
            or record.get("quality") != quality
            or record.get("touch") is not touch
            or record.get("streaming") is not True
        ):
            raise ValueError(f"{path.name}: unexpected device, input, viewport, graphics quality or streaming")
        if len(record["views"]) != 1:
            raise ValueError(f"{path.name}: expected one measured camera per record")
        view = record["views"][0]
        name = view["name"]
        if name not in LABELS or name in views:
            raise ValueError(f"{path.name}: unknown or repeated camera {name}")
        if not (
            view["usable"] and view["settled"] and view["streamRequestOK"]
            and view["positionError"] < 0.15 and view["viewAlignment"] > 0.999
            and view["frames"] >= 60 and view["streamedNearbyMeshParts"] > 0
            and view["sceneTrianglePeak"] > 0 and view["fps"] > 0
        ):
            raise ValueError(f"{path.name}: incomplete render measurement at {name}")
        mesh = view["frustumMeshOrientedBounds"]["count"]
        if mesh <= 0 or int(mesh) != mesh:
            raise ValueError(f"{path.name}: invalid city MeshPart count at {name}")
        views[name] = view
    if views.keys() != LABELS.keys():
        raise ValueError(f"{path.name}: missing cameras {sorted(LABELS.keys() - views.keys())}")
    return views


def replace_rows(source, captures):
    heading = source.index("## Производительность")
    start = source.index("| Точка |", heading)
    stop = source.index("\n\n", start)
    original = table = source[start:stop]
    for name, label in LABELS.items():
        fields = []
        for views in captures:
            view = views[name]
            fields.extend([view["frustumMeshOrientedBounds"]["count"], view["sceneTrianglePeak"]])
        values = " | ".join(f"{int(value):,}".replace(",", "\u202f") for value in fields)
        line = f"| {label} | {values} |"
        pattern = rf"^\| {re.escape(label)} \|(?: [\d\s\u202f\u00a0]+ \|){{4}}$"
        table, count = re.subn(pattern, line, table, flags=re.MULTILINE)
        if count != 1:
            raise ValueError(f"Expected one numeric table row for {label}, found {count}")
    if len(original.splitlines()) != 2 + len(LABELS):
        raise ValueError("The performance table has changed; check its columns and rows")
    return source[:start] + table + source[stop:]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--phone", type=Path, default=CAPTURES / "performance-mobile-simulator.json")
    parser.add_argument("--desktop", type=Path, default=CAPTURES / "performance-foreground.json")
    parser.add_argument("--report", type=Path, default=ROOT / "docs/ROADS_TRAFFIC.md")
    parser.add_argument("--write", action="store_true", help="Replace only the numeric table rows")
    args = parser.parse_args()
    phone = read_capture(args.phone, "samsung_galaxy_a06", [705, 338], "QualityLevel1", True)
    desktop = read_capture(args.desktop, "default", [1078, 685], "Automatic", False)
    for name in LABELS:
        if math.dist(phone[name]["position"], desktop[name]["position"]) > 0.015:
            raise ValueError(f"Camera poses differ between phone and desktop at {name}")
    source = args.report.read_text()
    updated = replace_rows(source, (phone, desktop))
    if args.write and source != updated:
        if args.report.read_text() != source:
            raise RuntimeError("The report changed while preparing the measurements")
        args.report.write_text(updated)
    for name, records in (("phone", phone), ("desktop", desktop)):
        fps = [view["fps"] for view in records.values()]
        worst = max(records, key=lambda camera: records[camera]["sceneTrianglePeak"])
        print(f"{name}: {len(fps)} usable views, {min(fps):.2f}–{max(fps):.2f} FPS, "
              f"{min(view['frames'] for view in records.values())}–{max(view['frames'] for view in records.values())} frames, "
              f"peak {records[worst]['sceneTrianglePeak']} at {worst}")
    print("Table matches" if source == updated else ("Table updated" if args.write else "New values ready"))


if __name__ == "__main__":
    main()
