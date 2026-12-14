# -*- coding: utf-8 -*-
"""Original ground-level details for the landmark architecture, not facade decals."""
from asset_library.quality_commercial import floor


def station_lobby(g, Geometry):
    lobby = Geometry()
    floor(lobby, 56, 32)
    # The room is genuinely hollow. The old solid plinth and entry wall are removed.
    lobby.box((0, -15.7, 6), (56, .6, 11.6), 'ivoryStone')
    for side in (-1, 1):
        lobby.box((side * 27.7, 0, 6.4), (.13, 32, 9.8), 'glassLight')
        for y in (-16, -8, 0, 8, 16):
            lobby.box((side * 27.8, y, 6.1), (.35, .24, 11.3), 'silver')
        lobby.box((side * 27.3, 0, 1), (.15, 32, 1.4), 'stone')
    lobby.box((0, 0, 11.9), (56, 32, .4), 'cream')
    # Recessed double entrance: 8 studs of clear passage; parked door leaves.
    for a, b in ((-28, -4), (4, 28)):
        lobby.box(((a + b) / 2, 16, 5.6), (b - a, .13, 10.3), 'glassLight')
        for x in range(a, b + 1, 4):
            lobby.box((x, 16.1, 5.7), (.18, .35, 10.5), 'silver')
    for side in (-1, 1):
        lobby.box((side * 3.95, 14.5, 5.5), (.1, 3, 10.3), 'glassLight')
        lobby.tube((side * 3.8, 15, 3.8), (side * 3.8, 15, 5.4), .07, 'silver', 8)
    lobby.box((0, 16.3, 11.1), (57, .9, 1.0), 'warmMetal')
    lobby.box((0, 16.6, 10.9), (55, .2, .2), 'lamp')
    # Ticket desks, bag shelves and a clear central circulation aisle.
    for x in (-16, 16):
        lobby.box((x, -10, 1.8), (13, 3.5, 3.0), 'wood')
        lobby.box((x, -10, 3.5), (13.4, 3.8, .25), 'stone')
        lobby.box((x, -10.9, 4.0), (1.6, .18, 1.1), 'dark')
        lobby.box((x, -10.75, 4.0), (1.3, .025, .8), 'glassLight')
        lobby.box((x, -10, .7), (13.3, 3.8, .18), 'silver')
    # Two linked three-seat benches on each side, metal sleds and padded seats.
    for x in (-19, 19):
        for y in (-1, 8):
            for i in (-1, 0, 1):
                xx = x + i * 2.6
                lobby.box((xx, y, 1.65), (2.3, 2.4, .25), 'teal')
                lobby.box((xx, y - 1, 2.7), (2.3, .3, 2.0), 'teal')
                for side in (-1, 1):
                    lobby.tube((xx + side * .9, y - .8, .2), (xx + side * .9, y + .8, .2), .075, 'silver', 8)
                    lobby.tube((xx + side * .9, y, .2), (xx + side * .9, y, 1.5), .075, 'silver', 8)
    # Modeled board surrounds, two compact ticket machines and ceiling baffles.
    lobby.box((0, -15.2, 7.7), (31, .3, 4), 'dark')
    for x in (-24, 24):
        lobby.box((x, -11, 2.8), (2.0, 1.5, 5), 'metal')
        lobby.box((x, -10.2, 3.8), (1.6, .1, 1.5), 'glassLight')
        lobby.box((x, -10.1, 2.3), (.9, .1, .14), 'dark')
    for x in (-18, 0, 18):
        for y in (-8, 8):
            lobby.box((x, y, 11.5), (7, 1.3, .15), 'dark')
            lobby.box((x, y, 11.4), (6.7, 1.0, .06), 'lamp')
    start = len(g.faces)
    g.mesh([(x - 3, y + 40, z) for x, y, z in lobby.vertices], lobby.faces, 'cream')
    g.materials[start:], g.smooth[start:] = lobby.materials, lobby.smooth


def build(Geometry, window):
    from asset_library.landmarks import station, soyuz, theatre
    from asset_library.quality_commercial import bevel
    return [station(Geometry, quality=True),
            bevel(soyuz(Geometry), .035, 1, min_length=10),
            bevel(theatre(Geometry, window), .04, 1, min_length=10)]

