"""Offline geometry tests for the as-built environment repair. Requires shapely 2.1."""

import math
import unittest
from collections import Counter
from shapely.geometry import LineString, Point, Polygon
from shapely import STRtree, union_all
from bake_environment import HERE, Plan, load, shape, strips


class EnvironmentTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.plan = Plan()
        cls.data = load(HERE / "environment.json")
        cls.model_sizes = cls.plan.dims

        def pieces(rows):
            return union_all([Polygon(r) for r in rows])

        cls.asphalt = pieces(cls.data["asphalt"])
        cls.walk = pieces(cls.data["sidewalk"])
        cls.newwalk = pieces(cls.data["walkNew"])
        cls.full = cls.plan.tarmac.union(cls.asphalt)
        cls.soil = {k: pieces(v) for k, v in cls.data["soil"].items()}

    def test_surface_partition_is_disjoint(self):
        layers = {
            "original asphalt": self.plan.tarmac,
            "added asphalt": self.asphalt,
            "walk": self.walk,
            "walk extensions": self.newwalk,
            **self.soil,
        }
        names = list(layers)
        for i, k in enumerate(names):
            for j in names[:i]:
                self.assertLess(layers[k].intersection(layers[j]).area, 0.07, (k, j))
        for k in ("asphalt", "sidewalk", "walkNew"):
            cells = [Polygon(r) for r in self.data[k]]
            self.assertLess(sum(c.area for c in cells) - union_all(cells).area, 0.02, k)

    def test_fuel_and_garage_access(self):
        fuel = Polygon(self.plan.rows["Business", "Fuel_006"]["corners"])
        self.assertLess(fuel.difference(self.full.buffer(0.02)).area, 0.05)
        for i, row in enumerate(self.data["guides"]):
            lane = LineString([row[:2], row[2:4]])
            sweep = lane.buffer((row[4] - 0.35) / 2, cap_style="flat")
            self.assertLess(
                lane.difference(self.full.buffer(0.04)).length, 0.1, ("centreline", i)
            )
            self.assertLess(
                sweep.difference(self.full.buffer(0.06)).area,
                0.5,
                ("driveway width", i),
            )
        self.assertGreater(
            abs(self.data["guides"][0][0] - self.data["guides"][1][0]), 65
        )
        for k, o in self.plan.rows.items():
            if not o.get("corners") or k == ("Business", "Fuel_006"):
                continue
            self.assertLess(
                self.asphalt.intersection(Polygon(o["corners"])).area, 0.07, k
            )
            if o.get("door"):
                self.assertLess(
                    self.asphalt.intersection(
                        strips(o["door"], o["path"], o.get("wide", 5))
                    ).area,
                    0.08,
                    k,
                )

    def test_street_seam_and_endpoints(self):
        for z in (135, 138, 165, 168):
            path = LineString([(-170.98, z), (-125, z)])
            self.assertLess(
                path.difference(self.walk.union(self.newwalk).buffer(0.015)).length,
                0.015,
                z,
            )
        self.assertGreaterEqual(len(self.data["caps"]), 18)
        self.assertTrue(
            any(
                o["group"] == "StationSeam" and o["source"] == "Night_bench_park"
                for o in self.data["objects"]
            )
        )
        self.assertEqual(len(self.data["stops"]), 9)

    def test_collections_and_playgrounds_have_room(self):
        records = self.data["objects"]
        footprints = []
        for r in records:
            w, _, d = self.model_sizes[r["source"]]
            sc = r["scale"]
            footprints.append(shape(r["at"], w * sc, d * sc, r["yaw"]))
        tree = STRtree(footprints)
        for i, g in enumerate(footprints):
            for j in tree.query(g, predicate="intersects"):
                if i < j:
                    self.assertLess(
                        g.intersection(footprints[j]).area,
                        0.09,
                        (records[i], records[j]),
                    )
        for court in ("LilacYard", "PoplarYard", "NewEstateYard"):
            items = [r for r in records if r["group"] == court]
            cars = [r for r in items if "paint" in r]
            self.assertGreaterEqual(len(set(r["source"] for r in cars)), 4, court)
            self.assertGreaterEqual(len(set(r["paint"] for r in cars)), 4, court)
            names = {r["source"] for r in items}
            for expected in (
                "Night_swings",
                "Night_clothesline",
                "Night_pull_up_bars",
                "Night_soviet_bin",
                "In_Wheeled_Bin_02",
                "Tree_Birch",
            ):
                self.assertIn(expected, names, court)
            for car in cars:
                self.assertLess(
                    footprints[records.index(car)]
                    .difference(self.full.buffer(0.03))
                    .area,
                    0.01,
                    car,
                )
        self.assertEqual(len([r for r in records if r["group"] == "GarageCourt"]), 4)
        self.assertEqual(
            len([r for r in records if r["group"] == "PorchFurniture"]), 58
        )

    def test_surveyed_facades_and_driveway_ends(self):
        for index, entry, outward in [
            (96, (285.184, 596.186), (-.999712, .023993)),
            (106, (982.516, 1262.377), (.987428, -.158069)),
        ]:
            row = self.data["objects"][index - 1]
            basket = Point(row["at"])
            door = LineString([entry, (entry[0] + outward[0] * 9, entry[1] + outward[1] * 9)])
            self.assertEqual(row["source"], "Night_soviet_bin")
            self.assertGreater(door.distance(basket), 5)
        for x, z, tx, tz, width in self.data["guides"]:
            d = math.hypot(tx - x, tz - z)
            dx, dz = (tx - x) / d, (tz - z) / d
            for side in [-.38, 0, .38]:
                wheel = Point(tx + dx * 1.5 - dz * width * side, tz + dz * 1.5 + dx * width * side)
                self.assertTrue(self.full.buffer(.015).covers(wheel), (tx, tz, side))
        self.assertEqual(self.data["accessRevision"], 2)

    def test_industrial_and_village_counts(self):
        removed = dict(
            Counter(self.plan.rows[tuple(k)]["name"] for k in self.data["archive"])
        )
        self.assertEqual(
            (
                removed["Night_well"],
                removed["metal_tool_chest"],
                removed["Night_loading_ramp"],
            ),
            (60, 78, 39),
        )
        self.assertEqual(self.data["qa"]["loadingSites"], 12)
        rows = self.data["objects"]
        self.assertGreaterEqual(
            sum(r["source"] == "Night_shipping_container" for r in rows), 3
        )
        for i in range(1, 13):
            names = Counter(r["source"] for r in rows if r["group"] == f"Loading{i:02}")
            self.assertEqual(names["metal_tool_chest"] + names["Night_loading_ramp"], 2)
        self.assertEqual(self.data["qa"]["privateReplacements"]["vegetableBeds"], 24)
        self.assertEqual(self.data["theatre"]["source"], "Night_house_brick")


if __name__ == "__main__":
    unittest.main()
