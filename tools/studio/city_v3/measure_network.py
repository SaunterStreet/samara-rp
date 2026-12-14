"""Render the baked road graph and measure two traversals. Requires Pillow."""

import argparse
import heapq
import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont
from shapely.geometry import LineString
from shapely.ops import unary_union

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
METRES_PER_STUD = 0.28
TRIPS = [
    ("01", "Дачный край", "Восточный парк", (-2015, 1280), (2432, -477), "#ad522c"),
    ("02", "Привокзальная", "Заречье", (-171, 152), (380, -2560), "#2a777e"),
]


def road_graph(rows):
    roads = unary_union([LineString([r[:2], r[2:4]]) for r in rows if not r[5]])
    graph = {}
    for line in roads.geoms:
        coords = [tuple(round(n, 2) for n in p) for p in line.coords]
        for a, b in zip(coords, coords[1:]):
            d = math.dist(a, b)
            if d > 0:
                graph.setdefault(a, []).append((b, d))
                graph.setdefault(b, []).append((a, d))
    return graph


def shortest(graph, start, end):
    start = min(graph, key=lambda p: math.dist(start, p))
    end = min(graph, key=lambda p: math.dist(end, p))
    queue = [(0, start)]
    best = {start: 0}
    parents = {}
    while queue:
        d, node = heapq.heappop(queue)
        if node == end:
            path = [node]
            while path[-1] != start:
                path.append(parents[path[-1]])
            return list(reversed(path)), d
        if best[node] < d:
            continue
        for dest, cost in graph[node]:
            if d + cost < best.get(dest, math.inf):
                best[dest] = d + cost
                parents[dest] = node
                heapq.heappush(queue, (d + cost, dest))
    raise ValueError("Road centres do not form a continuous route")


def font(size, bold=False):
    for name in (
        "/System/Library/Fonts/Supplemental/Arial" + (" Bold" if bold else "") + ".ttf",
        "DejaVuSans" + ("-Bold" if bold else "") + ".ttf",
    ):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    raise RuntimeError("Install Arial or DejaVu Sans")


def decimal(k):
    return f"{k:.2f}".replace(".", ",")


def duration(seconds):
    i = round(seconds)
    return f"{i//60}:{i%60:02d}"


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--streets", type=Path, default=ROOT / "build/city_v3/streets.json")
    p.add_argument(
        "--output", type=Path, default=ROOT / "docs/images/city-v3/road-distances.png"
    )
    args = p.parse_args()
    network = json.loads((HERE / "network.json").read_text())
    data = json.loads(args.streets.read_text())
    graph = road_graph(data["maps"])
    canvas = Image.new("RGB", (1470, 985), "#f6f4ed")
    d = ImageDraw.Draw(canvas)
    ink = "#29362d"
    faint = "#626d63"

    def label(x, y, text, size=22, **kwargs):
        d.text(
            (x, y),
            text,
            font=font(size, kwargs.pop("bold", False)),
            fill=kwargs.pop("color", ink),
            **kwargs,
        )

    # A single aspect-preserving transform is essential when using a scale bar.
    def pos(p):
        return (76 + (p[0] + 2150) * 0.176, 169 + (p[1] + 2660) * 0.176)

    label(46, 25, "Дороги Самары", 46, bold=True)
    label(48, 85, "Длина проезда по осевым линиям уложенных улиц", 23, color=faint)
    d.line((46, 130, 1420, 130), fill="#c7ccc0", width=2)
    d.rectangle((38, 151, 946, 946), fill="#e5e8db")
    shore = network["shore"]
    d.polygon(
        [pos(q) for q in shore["near"] + list(reversed(shore["far"]))], fill="#abcbd2"
    )
    # Clip the river to the map frame before drawing routes and their legend.
    d.rectangle((0, 131, 37, 984), fill="#f6f4ed")
    d.rectangle((947, 131, 1469, 984), fill="#f6f4ed")
    d.rectangle((*pos((-1539, -475)), *pos((-171, 475))), fill="#d5d2bf")
    owner = [
        ((-1520, -456), (-304, -456)),
        ((-1520, -456), (-1520, 456)),
        ((-304, -456), (-304, 456)),
        ((-1520, 456), (-304, 456)),
        ((-1311, 152), (-171, 152)),
    ]
    for a, b in owner:
        d.line([pos(a), pos(b)], fill="#847c6b", width=3)
    for r in data["maps"]:
        d.line(
            [pos(r[:2]), pos(r[2:4])],
            fill="#b2b6a8" if r[5] else "#969d91",
            width=1 if r[5] else 2,
        )
    label(468, 296, "В О Л Г А", 19, anchor="mm", color="#47707a")
    label(960, 163, "Поездки", 30, bold=True)
    print("маршрут | stud | км | 40 км/ч | 50 км/ч")
    for j, (number, a, b, start, end, color) in enumerate(TRIPS):
        route, length = shortest(graph, start, end)
        coords = [pos(p) for p in route]
        d.line(coords, fill="#ffffff", width=8, joint="curve")
        d.line(coords, fill=color, width=5, joint="curve")
        for x, y in (coords[0], coords[-1]):
            d.ellipse(
                (x - 7, y - 7, x + 7, y + 7), fill=color, outline="#ffffff", width=2
            )
        y = 230 + 193 * j
        d.line((962, y + 12, 997, y + 12), fill=color, width=6)
        label(1009, y, a + " → " + b, 22, bold=True)
        km = length * METRES_PER_STUD / 1000
        label(962, y + 45, decimal(km) + " км", 35, bold=True, color=color)
        label(
            962,
            y + 99,
            f"40 км/ч   {duration(km*3600/40)}     50 км/ч   {duration(km*3600/50)}",
            21,
        )
        print(
            f"{a} → {b} | {length:.1f} | {km:.3f} | {duration(km*3600/40)} | {duration(km*3600/50)}"
        )
    x, y = 80, 925
    length = round(250 / METRES_PER_STUD * 0.176)
    d.line((x, y, x + length, y), fill=ink, width=4)
    for end in (x, x + length):
        d.line((end, y - 5, end, y + 5), fill=ink, width=3)
    label(x, y - 28, "250 м", 16)
    label(962, 642, "Масштаб", 26, bold=True)
    label(962, 687, "1 stud = 0,28 м", 22)
    label(962, 728, "Габарит городской сети", 21, color=faint)
    # Include the main city only; the separate village is beyond the river.
    coords = [
        tuple(p)
        for s in network["streets"]
        if s["id"] not in ("RiversideHighway", "FerryRoad")
        for p in s["points"]
    ]
    span = (
        lambda k: (max(p[k] for p in coords) - min(p[k] for p in coords))
        * METRES_PER_STUD
        / 1000
    )
    label(962, 762, decimal(span(0)) + " × " + decimal(span(1)) + " км", 27, bold=True)
    label(962, 835, "Время рассчитано для постоянной", 19, color=faint)
    label(962, 862, "скорости без остановок. Светофоры,", 19, color=faint)
    label(962, 889, "разгон и посадка добавят время.", 19, color=faint)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(args.output)


if __name__ == "__main__":
    main()
