"""Split the authored station into two honest <24k cosmetic assets.

Every face comes from the frozen production_landmarks assembly. Coordinates and
materials are unchanged. Runtime must place SamaraRailStationUpper beneath the
existing station Model using the SAME world frame and scale as the base.
No canonical export, runtime change, publication or file IO occurs here.
"""

import math

from asset_library import production_landmarks as authored

NAMES = ("SamaraRailStation", "SamaraRailStationUpper", "SoyuzMuseum", "KuibyshevOpera")


def station_base(Geometry):
    """The original assembly order, excluding only the complete round upper tower."""
    g = Geometry()
    outline, tops = authored.STATION_OUTLINE, authored.STATION_TOPS
    for i, a in enumerate(outline):
        j = (i + 1) % len(outline)
        authored._curtain(g, a, outline[j], 13, tops[i], tops[j], 7, 10)
    top = [(x, y, tops[i] + 0.2) for i, (x, y) in enumerate(outline)]
    vertices = top + [(8, 0, 107)] + [(x, y, z - 0.32) for x, y, z in top] + [(8, 0, 106.68)]
    faces = []
    for i in range(5):
        j = (i + 1) % 5
        faces += [(i, j, 5), (i + 6, 11, j + 6), (i, i + 6, j + 6, j)]
    g.mesh(vertices, faces, "silver")
    g.box((4, 0, 46), (68, 44, 68), "stationCore")
    g.box((4, 0, 6.1), (68, 44, 11.8), "stationCore")
    g.box((0, 0, 0.11), (150, 100, 0.22), "stone")
    for a, b in authored.STATION_LOWER:
        length = math.dist(a, b)
        g.box(
            ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 1.5),
            (length, 0.8, 2.6),
            "ivoryStone",
            math.atan2(b[1] - a[1], b[0] - a[0]),
        )
        authored._curtain(g, a, b, 2.8, 13, 13, max(2, math.ceil(length / 9)), 1, spandrel=False)
    authored._station_wings(g)
    authored._station_canopy(g)
    authored._station_clock(g)
    authored._station_lobby(g, Geometry)
    authored._extrude(g, [(-24, 80), (-24, 113), (9, 83)], -18, -17.3, "silver", 0)
    return g.build("SamaraRailStation")


def station_upper(Geometry):
    g = Geometry()
    authored._station_tower(g)
    return g.build("SamaraRailStationUpper")


def build(Geometry, window):
    del window
    objects = [
        station_base(Geometry),
        station_upper(Geometry),
        authored.soyuz(Geometry),
        authored.theatre(Geometry),
    ]
    for obj in objects:
        obj.data.calc_loop_triangles()
        # A conservative raw ceiling also guarantees the stricter packed gate.
        if len(obj.data.loop_triangles) >= 24000:
            raise ValueError(f"{obj.name} exceeds the unchanged <24k per-asset gate")
    return objects
