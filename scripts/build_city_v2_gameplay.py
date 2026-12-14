#!/usr/bin/env python3
"""Export Stage G public geometry from the accepted roads and newcomer block.

No asset imports, Studio changes, production place writes or profile operations.
Run after changing roads-network/cluster-layout. Runtime consumers use CityRegistry.
"""
import hashlib
import json
import math
from pathlib import Path

from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union

from city_v2_transit import build_transit, lane_axis, rounded_turns

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets/city-v2"


def rounded(p):
    return [round(float(v), 4) for v in p]


def tangent(line, at):
    a = line.interpolate(max(0, at - .2))
    b = line.interpolate(min(line.length, at + .2))
    dx, dz = b.x - a.x, b.y - a.y
    length = math.hypot(dx, dz)
    return dx / length, dz / length


def main():
    network_path = ASSETS / "roads-network.json"
    block_path = ASSETS / "cluster-layout.json"
    network = json.loads(network_path.read_text())
    inventory = json.loads((ASSETS / 'roads-surfaces.json').read_text())
    surfaces = inventory['surfaces']
    layout = json.loads((ASSETS / 'layout.json').read_text())
    walking_faces = [(row['y'], Polygon(t)) for row in surfaces
                     if row['layer'] in {'Asphalt', 'Paving', 'Curb', 'TramPlatform'}
                     for t in row['triangles']]

    def walking_height(position):
        point = Point(position)
        heights = [height for height, face in walking_faces if face.distance(point) < .005]
        assert heights, ('Stop without baked walking surface', position)
        return max(heights)
    roads = {r["id"]: (r, LineString(r["points"])) for r in network["roads"]}
    parking = {p["id"]: p for p in network["parking"]}
    reserves = {p["id"]: p for p in network["places"]}
    output = {
        "revision": "city-v2-stage-g-2",
        "sourceHashes": {p.name: hashlib.sha256(p.read_bytes()).hexdigest()
                         for p in (network_path, block_path, ASSETS / 'roads-surfaces.json', ASSETS / 'layout.json')},
        "generatorHash": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "generatorSources": {name: hashlib.sha256((ROOT / "scripts" / name).read_bytes()).hexdigest()
                             for name in ("city_v2_transit.py", "city_v2_geometry.py")},
        "places": {}, "addresses": [], "services": {}, "routes": {}, "stops": [],
        "aliases": {"Jobs": {}, "Stops": {}, "Addresses": {}},
    }
    # Positions are safe pedestrian points beside, rather than on, the reserved
    # carriageway. Every station below is local to one of these parcels.
    definitions = [
        ("School", "05", "School", [500, -6], "Автошкола"),
        ("Dealer", "06", "Dealer", [1118, -314], "Автосалон «Волнарий»"),
        ("Fuel", "07", "Fuel", [1996, -355], "АЗС «Волга»"),
        ("Factory", "08", "Factory", [-850, -165], "Завод"),
        ("Construction", "09", "Construction", [-1075, 556], "Стройплощадка"),
        ("CarCourier", "10", "CarCourier", [1150, 552], "Склад автокурьера"),
        ("Sanitation", "11", "Sanitation", [1371, 470], "Коммунальная служба"),
        ("Taxi", "12", "Taxi", [180, -465], "Таксопарк"),
        ("Postal", "13", "Postal", [-915, 150], "Почта"),
        ("Mechanic", "14", "Mechanic", [1030, 595], "СТО механика"),
        ("Bus", "15", "BusDepot", [1145, 912], "Автобусное депо"),
        ("Tram", "16", None, [500, 920], "Трамвайное депо"),
        ("Trolley", "17", "TrolleyDepot", [1060, 978], "Троллейбусное депо"),
        ("Impound", "18", "Impound", [915, 566], "Штрафстоянка"),
        ("Opera", "19", "Opera", [-1315, -410], "Театр"),
        ("Soyuz", "20", "Soyuz", [40, -725], "Музей «Союз»"),
        ("Quay", "21", "Quay", [-450, -1120], "Набережная"),
    ]
    for key, reserve, lot, pos, title in definitions:
        assert reserve in reserves and (lot is None or lot in parking)
        output["places"][key] = {"title": title, "position": [pos[0], .8, pos[1]],
                                 "parcel": reserve, "parking": lot}

    # Keep all six saved courier IDs. The first two are walkable from the block;
    # the remaining ones explore the new street network, all with a safe bay.
    address_definitions = [
        ("frunze18", "Фрунзе, 18 · привокзальный двор", "Station", [-780, -811]),
        ("frunze24", "Фрунзе, 24 · банковский квартал", "Bank", [-350, -644]),
        ("gorky16", "Горького, 16 · театральный квартал", "Opera", [-1315, -410]),
        ("razina22", "Разина, 22 · космический двор", "Soyuz", [40, -725]),
        ("leningrad34", "Ленинградская, 34 · почтовый двор", "Postal", [-915, 150]),
        ("kuybyshev56", "Куйбышева, 56 · деловой квартал", "School", [540, 126]),
    ]
    for key, title, lot, pos in address_definitions:
        center = parking[lot]["center"]
        bay_z = center[1] + (18 if pos[1] > center[1] else -18)
        assert math.dist(pos, [center[0], bay_z]) <= 40, (key, 'Courier bay too far from door')
        output["addresses"].append({"id": key, "title": title,
                                    "position": [pos[0], .8, pos[1]], "parking": lot,
                                    "bay": [center[0], 3.3, bay_z]})
        output["aliases"]["Addresses"][key] = key
    for prefix in ("Postal", "CarCourier", "Sanitation"):
        rows = []
        for i, lot in enumerate(("Bank", "Phone", "School"), 1):
            center = parking[lot]["center"]
            p = [center[0], .8, center[1] - 55]
            rows.append({"id": f"{prefix}_{i}", "position": p,
                         "bay": [center[0], 3.3, center[1] - 18],
                         "title": f"{'Подъезд' if prefix == 'Postal' else 'Пункт'} {i}"})
            output["aliases"]["Addresses"][f"{prefix}:{i}"] = f"{prefix}_{i}"
            output["aliases"]["Addresses"][f"{prefix}_{i}"] = f"{prefix}_{i}"
        output["services"][prefix] = rows
    jobs = ["MopedCourier", "Factory", "Construction", "CarCourier", "Sanitation",
            "Taxi", "Bus", "Postal", "Mechanic", "Tram", "Trolley"]
    output["aliases"]["Jobs"] = {k: k for k in jobs}
    output["aliases"]["Jobs"].update({"Courier": "MopedCourier", "construction": "Construction",
                                     "postal": "Postal", "mechanic": "Mechanic"})

    # Directed lane graph for taxi, van and sanitation routing. Intersections
    # split the accepted centerlines; each directed edge uses its right lane.
    split = unary_union([line for _, line in roads.values()])
    nodes, edges, keys, junctions = [], [], {}, {}

    def node(p):
        key = tuple(round(v, 3) for v in p)
        if key not in keys:
            keys[key] = len(nodes) + 1
            nodes.append(rounded(p))
        return keys[key]

    for piece in split.geoms:
        midpoint = piece.interpolate(.5, normalized=True)
        meta, whole = min(roads.values(), key=lambda row: row[1].distance(midpoint))
        coords = list(piece.coords)
        if whole.project(Point(coords[-1])) < whole.project(Point(coords[0])):
            coords.reverse()
        for reverse in (False, True):
            if reverse and meta.get("oneway"):
                continue
            chain = list(reversed(coords)) if reverse else coords
            lane = LineString(chain).offset_curve(meta["width"] / 2 - 7.5,
                                                  join_style="round")
            if lane.geom_type != "LineString" or len(lane.coords) < 2:
                continue
            ids = [node(p) for p in lane.coords]
            for a, b in zip(ids, ids[1:]):
                edges.append([a, b, meta["id"], meta["width"], False])
            start, end = tuple(rounded(chain[0])), tuple(rounded(chain[-1]))
            junctions.setdefault(start, {"in": [], "out": []})["out"].append(ids[0])
            junctions.setdefault(end, {"in": [], "out": []})["in"].append(ids[-1])
    for junction in junctions.values():
        for a in junction["in"]:
            for b in junction["out"]:
                if a != b:
                    edges.append([a, b, "Junction", 30, True])
    output["graph"] = {"nodes": nodes, "edges": edges}

    output["routes"], output["stops"], output["transitAudit"] = build_transit(
        network, inventory, layout, walking_height)
    for stop in output["stops"]:
        output["aliases"]["Stops"][stop["id"]] = stop["id"]

    # Keep the STOP/signal exercise; the road lap uses actual directed lanes
    # and asphalt-contained turns, rather than four approximate corner chords.
    # Native input exposed curb grounding at S4/S3 and S2/S1, and a false lane
    # penalty after a legal wide S1/S4 turn. Do not tune the vehicle to hide it.
    asphalt = unary_union([Polygon(t) for row in surfaces
                           if row['layer'] == 'Asphalt' for t in row['triangles']])
    school_loop, school_turns = rounded_turns(lane_axis({'points': [
        [600, -500], [800, 500], [-600, 600], [-680, -170], [600, -500]
    ]}, roads), asphalt.buffer(-6.4).buffer(.002))
    first = school_loop.project(Point(760, 345))
    # Return through the authored School driveway, not through its northern curb.
    # The road/driveway intersection is a right turn with a 15-stud centre radius.
    access = parking['School']['access']
    corner_at = school_loop.project(Point(access[0]))
    corner = school_loop.interpolate(corner_at)
    last = corner_at - 15 + school_loop.length
    distances, cursor = [first, last], 0.
    for a, b in zip(school_loop.coords, list(school_loop.coords)[1:]):
        cursor += math.dist(a, b)
        distance = cursor if cursor >= first else cursor + school_loop.length
        if first < distance < last:
            distances.append(distance)
    distances.sort()
    distances = [value for a, b in zip(distances, distances[1:])
                 for value in [a + (b - a) * j / math.ceil((b - a) / 80)
                               for j in range(math.ceil((b - a) / 80))]] + [last]
    lap = [school_loop.interpolate(d % school_loop.length).coords[0] for d in distances]
    lap_line = LineString(lap)
    clearance = lap_line.distance(asphalt.boundary)
    assert asphalt.covers(lap_line) and clearance >= 6.4, ('School curb clearance', clearance)
    # Reach the actual driveway mouth before turning onto the street. The
    # former (690, 40) target cut the western curb on the way to (710, 90).
    school_path = [[access[0][0], 3.3, access[0][1]], [710, 3.3, 90], [729, 3.3, 190]]
    school_path += [[round(x, 4), 3.3, round(z, 4)] for x, z in lap]
    u = tangent(school_loop, corner_at)
    v = tangent(LineString(access), 0)
    start = (corner.x - u[0] * 15, corner.y - u[1] * 15)
    center = (start[0] + v[0] * 15, start[1] + v[1] * 15)
    initial = math.atan2(start[1] - center[1], start[0] - center[0])
    entry = [(center[0] + 15 * math.cos(initial + math.pi / 2 * i / 8),
              center[1] + 15 * math.sin(initial + math.pi / 2 * i / 8)) for i in range(1, 9)]
    entry += [(620, LineString(access).interpolate(LineString(access).project(Point(620, 54))).y),
              (550, 68), (532, 70)]
    # North-facing final bay: a normal right turn from the parking aisle.
    entry += [(532 + 13 * math.cos(math.pi / 2 + math.pi / 2 * i / 8),
               57 + 13 * math.sin(math.pi / 2 + math.pi / 2 * i / 8)) for i in range(1, 9)]
    entry += [(519, 47)]
    school_path += [[round(x, 4), 3.3, round(z, 4)] for x, z in entry]
    normal = [.1961161351, 0, .9805806757]
    output['school'] = {'path': school_path, 'stopLine': [731, .8, 201],
                        'signalLine': [749, .8, 291], 'signalExit': [753, .8, 310],
                        'normal': normal, 'bay': [519, .8, 47],
                        'bayDirection': [0, 0, -1], 'baySize': [14, 26],
                        'roadLap': {'first': 4, 'last': 3 + len(lap),
                                    'minimumCurbClearance': round(clearance, 4),
                                    'turns': school_turns},
                        'parkingApproach': {'first': 3 + len(lap), 'last': len(school_path)}}
    titles = {'Station': 'Вокзал', 'NewBank': 'Банковский квартал', 'Taxi': 'Таксопарк',
              'SouthEast': 'Восточный бульвар', 'Depot': 'Депо', 'Industrial': 'Промзона',
              'SouthCenter': 'Южное кольцо', 'Construction': 'Стройплощадка',
              'Postal': 'Почтовый квартал', 'East': 'Восточная улица',
              'Square': 'Городской сквер', 'Civic': 'Центральный квартал',
              'West': 'Западная улица', 'SouthWest': 'Западный бульвар', 'Market': 'Рынок'}
    for row in output['stops']:
        tail = row['id'].split('_', 1)[1]
        row['name'] = titles.get(tail, 'Городская остановка ' + tail.rsplit('_', 1)[-1])
    path = ASSETS / "stage-g-layout.json"
    path.write_text(json.dumps(output, ensure_ascii=False, indent=2) + "\n")
    print(f"Stage G: {len(output['places'])} places, 11 jobs, 6 courier addresses, "
          f"{len(output['stops'])} stops, {len(nodes)} lane nodes / {len(edges)} directed edges")
    print("Routes:", {key: (len(value['points']), value['fleet'])
                      for key, value in output['routes'].items()})


if __name__ == "__main__":
    main()
