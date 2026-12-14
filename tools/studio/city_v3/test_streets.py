"""Run: python -m unittest discover -s tools/studio/city_v3 -p test_streets.py"""

import json
import math
import unittest

import shapely
from shapely.geometry import LineString, Point, Polygon, box

from bake_streets import HERE, bake, frame


class CityStreetsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.plan = json.loads((HERE / "network.json").read_text())
        cls.districts = json.loads((HERE / "districts.json").read_text())
        cls.data, cls.routes = bake(cls.plan, cls.districts)
        cls.surfaces = {}
        for name, cells in cls.data["layers"].items():
            pieces = [Polygon(v) for v in cells]
            # Measure the exported triangles exactly as Studio receives them.
            # Re-snapping a T junction can introduce a fictitious sliver.
            cls.surfaces[name] = shapely.union_all(pieces)

    def test_surfaces_share_edges_and_have_local_bounds(self):
        for name, rows in self.data["layers"].items():
            pieces = [Polygon(v) for v in rows]
            self.assertAlmostEqual(
                sum(p.area for p in pieces), self.surfaces[name].area, places=4
            )
            for p in pieces:
                x, z, x1, z1 = p.bounds
                self.assertLessEqual(max(x1 - x, z1 - z), 256.01)
        # Rounding independently tiled clipped polygons to a millistud can
        # produce microscopic slivers along hundreds of kilometres of edges.
        for a, b in (
            ("Asphalt", "Sidewalk"),
            ("Median", "Asphalt"),
            ("Median", "Sidewalk"),
        ):
            self.assertLess(self.surfaces[a].intersection(self.surfaces[b]).area, 0.04)

    def test_station_seams_and_preserved_roads(self):
        road = self.surfaces["Asphalt"]
        walk = self.surfaces["Sidewalk"]
        for z in (140, 152, 164):
            self.assertLess(road.distance(Point(-171, z)), 0.001)
        for z in (-475, 475):
            self.assertLess(walk.distance(Point(-304, z)), 0.001)
        for layer in self.surfaces.values():
            for protected in (
                box(-1539, -475, -285, -437),
                box(-1539, -437, -1501, 468),
                box(-323, -437, -285, 468),
                box(-1532, 437, -292, 475),
                box(-1311, 133, -171, 171),
            ):
                self.assertLess(layer.intersection(protected).area, 0.001)
            self.assertLess(layer.intersection(box(-57.1, 486, 57, 1094)).area, 0.001)

    def test_every_driveway_reaches_a_parking_space_and_the_map(self):
        spaces = self.districts["spec"]["spaces"]
        maps = [LineString([p[:2], p[2:4]]) for p in self.data["maps"] if not p[5]]
        for name, values in spaces.items():
            if name == "Work":
                continue
            for x, z, _ in values:
                p = Point(x, z)
                self.assertLess(self.surfaces["Asphalt"].distance(p), 0.001)
                self.assertLess(min(line.distance(p) for line in maps), 0.001)

    def test_dudo_aisle_connects_across_station_street(self):
        from collections import defaultdict
        from shapely.ops import unary_union

        guides = self.data["maps"] + self.data["stage1"]
        lines = unary_union([LineString([p[:2], p[2:4]]) for p in guides if not p[5]])
        neighbors = defaultdict(set)
        for line in lines.geoms:
            for a, b in zip(line.coords, list(line.coords)[1:]):
                neighbors[a].add(b)
                neighbors[b].add(a)
        found = {(-810, 183)}
        todo = list(found)
        while todo:
            for p in neighbors[todo.pop()]:
                if p not in found:
                    found.add(p)
                    todo.append(p)
        self.assertIn((-171, 152), found)
        self.assertIn((565, 905), found)

    def test_scheduled_fleet_wheels_fit_even_at_corners_and_depot_returns(self):
        # Wheel positions of the actual Class configurations in ServiceVehicleConfig.
        asphalt = self.surfaces["Asphalt"].buffer(0.02)
        shapely.prepare(asphalt)
        for kind, wheelbase, track in (
            ("Bus", 20, 9.2),
            ("Trolley", 20, 9.2),
            ("Minibus", 8, 7.2),
        ):
            coordinates = self.routes[kind]["points"]
            path = LineString(coordinates)
            count = math.ceil(path.length / 2)
            for i in range(count):
                s = i * path.length / count
                a = path.interpolate((s - 9) % path.length)
                b = path.interpolate((s + 9) % path.length)
                hand = math.hypot(b.x - a.x, b.y - a.y)
                self.assertGreater(hand, 1, (kind, s))
                dx, dz = (b.x - a.x) / hand, (b.y - a.y) / hand
                center = path.interpolate(s)
                for forward in (-wheelbase / 2, wheelbase / 2):
                    for right in (-track / 2, track / 2):
                        x = center.x + dx * forward - dz * right
                        z = center.y + dz * forward + dx * right
                        self.assertTrue(
                            asphalt.covers(Point(x, z)), (kind, round(s, 1), x, z)
                        )
            closed = coordinates[:-1]
            for i, b in enumerate(closed):
                a, c = closed[i - 1], closed[(i + 1) % len(closed)]
                alignment = sum((b[k] - a[k]) * (c[k] - b[k]) for k in (0, 1)) / (
                    math.dist(a, b) * math.dist(b, c)
                )
                self.assertGreater(alignment, 0.65, (kind, "reversing waypoint", b))

    def test_east_depot_turns_fit_the_bus_steering_geometry(self):
        # The scheduled bus exceeded its 9-stud lateral corridor at the
        # first corner. All depot return services share the two T6 approaches.
        for kind in ("Bus", "Trolley", "Minibus"):
            route = LineString(self.routes[kind]["points"])
            junctions = [(1790, -684), (2432, -684)]
            if kind == "Bus":
                junctions.append((2200, 700))
            for junction in junctions:
                corner = route.project(Point(junction))
                for offset in range(-82, 83, 2):
                    a, b, c = [
                        route.interpolate((corner + offset + d) % route.length)
                        for d in (-9, 0, 9)
                    ]
                    ux, uz = b.x - a.x, b.y - a.y
                    vx, vz = c.x - b.x, c.y - b.y
                    angle = abs(math.atan2(ux * vz - uz * vx, ux * vx + uz * vz))
                    self.assertLessEqual(
                        angle, 9 / 45, (kind, junction, offset, "radius under 45 studs")
                    )

    def test_market_bus_turn_fits_steering_and_preserves_the_corner_house(self):
        # Circumradii use the actual exported vertices, which are unevenly spaced.
        points = self.routes["Bus"]["points"]
        radii = []
        for a, b, c in zip(points, points[1:], points[2:]):
            if math.dist(b, (155, 116)) >= 83:
                continue
            twice_area = abs((b[0] - a[0]) * (c[1] - a[1])
                             - (b[1] - a[1]) * (c[0] - a[0]))
            if twice_area > 0.0001:
                radii.append(math.dist(a, b) * math.dist(b, c) * math.dist(c, a) / (2 * twice_area))
        self.assertGreaterEqual(len(radii), 5)
        self.assertGreaterEqual(min(radii), 45)
        house = next(
            Polygon(plot["corners"])
            for district in self.districts["districts"]
            for plot in district["objects"]
            if plot["name"] == "In_Post_Soviet_Modular_House"
            and math.dist(plot["at"], (232, 170)) < 2
        )
        self.assertGreater(house.distance(self.surfaces["Sidewalk"]), 0.2)
        self.assertGreater(house.distance(self.surfaces["Asphalt"]), 5)

    def test_contact_poles_clear_stops_and_adjacent_street_furniture(self):
        fixtures = shapely.STRtree(
            [
                (
                    Polygon(item["corners"])
                    if item.get("corners")
                    else Point(item["at"]).buffer(1.4)
                )
                for district in self.districts["districts"]
                for item in district["objects"]
                if not item["name"].startswith("@")
            ]
        )
        for pole in self.data["trolley"]:
            if len(pole) > 4 and pole[4] is False:
                continue
            base = Point(pole[2:4])
            self.assertGreaterEqual(self.surfaces["Asphalt"].distance(base), 4.49)
            self.assertEqual(
                len(fixtures.query(base.buffer(0.59), predicate="intersects")), 0
            )

    def test_dispatch_lamp_clears_the_bus_departure_sensor(self):
        # Native chassis pose at the fourth platform when the stationary bus
        # first found a collidable streetlamp 24.5 studs ahead.
        x, z = 2304.641, -100.882
        dx, dz = 0.605172, -0.796095
        probe = Polygon([
            (x + dx * ahead - dz * side, z + dz * ahead + dx * side)
            for ahead, side in [(15.5, -5.7), (33.5, -5.7), (33.5, 5.7), (15.5, 5.7)]
        ])
        change = next(item for item in self.plan["bayLamps"] if item["id"] == "Light190")
        marker = next(item for item in self.districts["spec"]["lights"] if item["id"] == "Light190")
        self.assertEqual(marker["frame"][:2], change["to"])
        self.assertGreater(probe.distance(Point(change["to"]).buffer(1.40)), 8)

    def test_stops_lanes_and_depot_access(self):
        for key, route in self.routes.items():
            path = LineString(route["points"])
            self.assertLessEqual(len(route["points"]), 512)
            self.assertTrue(
                all(
                    math.dist(a, b) > 0.05
                    for a, b in zip(route["points"], route["points"][1:])
                )
            )
            yaw = math.radians(route["parking"][2])
            look = (-math.sin(yaw), -math.cos(yaw))
            distance = path.project(Point(route["parking"][:2]))
            _, tangent, _ = frame(path, distance)
            dot = look[0] * tangent[0] + look[1] * tangent[1]
            self.assertGreater(dot, 0.999, f"{key}: departure bay faces against route")
            if key != "Tram":
                self.assertLess(
                    path.difference(self.surfaces["Asphalt"].buffer(0.08)).length, 0.01
                )
            if key == "School":
                self.assertEqual(len(route["points"]), 6)
                continue
            self.assertGreaterEqual(len(route["stops"]), 8 if key == "Tram" else 2)
            self.assertLessEqual(len(route["stops"]), 16)
            self.assertLess(path.distance(Point(route["parking"][:2])), 0.02)
            door = self.districts["spec"]["sites"][key][:2]
            self.assertLess(
                math.dist(door, route["parking"][:2]), 130 if key == "Tram" else 70
            )
            for stop in route["stops"]:
                p = Point(stop["position"])
                self.assertLess(path.distance(p), 10)
                if key != "Tram":
                    self.assertLess(self.surfaces["Sidewalk"].distance(p), 0.001)
        tr = self.routes["Tram"]
        stop_x = [s["position"][0] for s in tr["stops"]]
        self.assertEqual(stop_x, sorted(stop_x, reverse=True))


if __name__ == "__main__":
    unittest.main()
