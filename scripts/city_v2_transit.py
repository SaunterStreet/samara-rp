"""Offline transit lanes and bounded circular turns on the baked road surfaces."""
import math

from shapely.geometry import LineString, Point, Polygon
from shapely.ops import substring, unary_union

from city_v2_geometry import smooth_path


def unit(a, b):
    x, z = b[0] - a[0], b[1] - a[1]
    length = math.hypot(x, z)
    assert length > .001
    return x / length, z / length


def tangent(line, at):
    return unit(line.interpolate(max(0, at - .1)).coords[0],
                line.interpolate(min(line.length, at + .1)).coords[0])


def intersection(a, b, c, d):
    u, v = unit(a, b), unit(c, d)
    cross = u[0] * v[1] - u[1] * v[0]
    if abs(cross) < .00001:
        return None
    t = ((c[0] - b[0]) * v[1] - (c[1] - b[1]) * v[0]) / cross
    point = (b[0] + u[0] * t, b[1] + u[1] * t)
    return point if max(math.dist(point, b), math.dist(point, c)) < 100 else None


def lane_axis(itinerary, roads):
    legs = []
    for a, b in zip(itinerary['points'], itinerary['points'][1:]):
        choices = []
        for meta, line in roads.values():
            da, db = line.distance(Point(a)), line.distance(Point(b))
            if max(da, db) < 60:
                first, last = line.project(Point(a)), line.project(Point(b))
                choices.append((da + db + abs(last - first) * .00001, meta, line, first, last))
        assert choices, ('Disconnected itinerary', a, b)
        _, meta, line, first, last = min(choices, key=lambda row: row[0])
        center = substring(line, first, last)
        # A0 has two lanes per direction. Use its inner lane between stops;
        # the curb lane is joined smoothly only for an authored boarding bay.
        median = meta.get('median', 0)
        offset = median / 2 + (meta['width'] - median) / (8 if meta['width'] >= 50 else 4)
        lane = center.offset_curve(offset, join_style='mitre')
        assert lane.geom_type == 'LineString' and len(lane.coords) > 1
        legs.append(list(lane.coords))
    for i in range(len(legs)):
        prev, following = legs[i], legs[(i + 1) % len(legs)]
        joint = intersection(prev[-2], prev[-1], following[0], following[1])
        if joint:
            prev[-1] = following[0] = joint
        elif math.dist(prev[-1], following[0]) < .05:
            following[0] = prev[-1]
    result = []
    for leg in legs:
        for p in leg:
            if not result or math.dist(p, result[-1]) > .01:
                result.append(p)
    if math.dist(result[0], result[-1]) > .01:
        result.append(result[0])
    return LineString(result).simplify(.12)


def rounded_turns(line, safe):
    vertices = list(line.coords)[:-1]
    result, radii = [], []
    for i, b in enumerate(vertices):
        a, c = vertices[i - 1], vertices[(i + 1) % len(vertices)]
        u, v = unit(a, b), unit(b, c)
        angle = math.acos(max(-1, min(1, u[0] * v[0] + u[1] * v[1])))
        sign = 1 if u[0] * v[1] - u[1] * v[0] > 0 else -1
        if angle < math.radians(3):
            result.append(b)
            continue
        assert angle < math.radians(150), ('Reversing lane junction', b, math.degrees(angle))
        radius = min(65, .44 * min(math.dist(a, b), math.dist(b, c)) / math.tan(angle / 2))
        selected = None
        while radius >= 2:
            trim = radius * math.tan(angle / 2)
            start = (b[0] - u[0] * trim, b[1] - u[1] * trim)
            center = (start[0] - u[1] * sign * radius, start[1] + u[0] * sign * radius)
            initial = math.atan2(start[1] - center[1], start[0] - center[0])
            steps = max(3, math.ceil(angle / math.radians(6)))
            arc = [(center[0] + radius * math.cos(initial + sign * angle * j / steps),
                    center[1] + radius * math.sin(initial + sign * angle * j / steps))
                   for j in range(steps + 1)]
            if safe.covers(LineString(arc)):
                selected = arc
                break
            radius *= .9
        assert selected, ('Turn has no asphalt clearance', b)
        result.extend(selected)
        if angle > math.radians(20):
            radii.append({'position': [round(b[0], 3), round(b[1], 3)],
                          'radius': round(radius, 3), 'angle': round(math.degrees(angle), 2)})
    result.append(result[0])
    return LineString(result), radii


def build_transit(network, inventory, layout, walking_height):
    asphalt = unary_union([Polygon(t) for row in inventory['surfaces']
                           if row['layer'] == 'Asphalt' for t in row['triangles']])
    safe = asphalt.buffer(-5.6).buffer(.002)
    roads = {r['id']: (r, LineString(r['points'])) for r in network['roads']}
    routes, stops_out, audit = {}, [], {}
    for kind, itinerary in network['routes'].items():
        radii = []
        if kind == 'Tram':
            definition = next(r for r in layout['rails'] if r['id'] == 'TramLoop')
            lane = smooth_path(definition['points'], fixed=layout.get('railJunctions', []), radius=85)
        else:
            lane, radii = rounded_turns(lane_axis(itinerary, roads), safe)
        detours = []
        samples = {0.: lane.coords[0], lane.length: lane.coords[-1]}
        cursor = 0.
        for a, b in zip(lane.coords, list(lane.coords)[1:]):
            cursor += math.dist(a, b)
            samples[cursor] = b
        for stop in [s for s in network['stops'] if s['line'] == kind]:
            board = list(stop['boarding'])
            authored_board = list(board)
            at = lane.project(Point(stop['position']))
            dx, dz = tangent(lane, at)
            if kind != 'Tram':
                nx, nz = board[0] - stop['position'][0], board[1] - stop['position'][1]
                extent = math.hypot(nx, nz)
                dx, dz = nz / extent, -nx / extent
                # Keep departure's full obstacle box clear of the downstream pole.
                if stop['id'] in {'Bus_Station', 'Trolley_Station', 'Trolley_Square'}:
                    board = [board[0] - dx * 20, board[1] - dz * 20]
                    at = lane.project(Point([stop['position'][0] - dx * 20,
                                             stop['position'][1] - dz * 20]))
                point = (board[0] + dz * 6.5, board[1] - dx * 6.5)
                near = lane.interpolate(at)
                shift = point[0] - near.x, point[1] - near.y
                detours.append((at, shift))
                for distance in list(samples):
                    delta = (distance - at + lane.length / 2) % lane.length - lane.length / 2
                    if abs(delta) < 90:
                        del samples[distance]
                for offset in range(-90, 91, 10):
                    distance = (at + offset) % lane.length
                    p = lane.interpolate(distance)
                    weight = math.cos(math.pi / 2 * min(1, abs(offset) / 75)) ** 2
                    samples[distance] = (p.x + shift[0] * weight, p.y + shift[1] * weight)
                samples[at] = point
                walking_board = [board[0] - dz * 2, board[1] + dx * 2]
            else:
                near = lane.interpolate(at)
                point = near.x, near.y
                samples[at] = point
                walking_board = board
            floor = walking_height(walking_board)
            stops_out.append({'id': stop['id'], 'kind': kind, 'name': stop['id'],
                              'position': [walking_board[0], floor, walking_board[1]],
                              'routePosition': [point[0], 0, point[1]],
                              'direction': [dx, 0, dz], 'laneId': stop.get('road', 'TramLoop'),
                              'authoredBoard': authored_board, 'legacy': stop['legacy']})
        def deformed(distance):
            p = lane.interpolate(distance % lane.length)
            base = p.x, p.y
            dx, dz = 0., 0.
            for at, shift in detours:
                delta = (distance - at + lane.length / 2) % lane.length - lane.length / 2
                if abs(delta) < 75:
                    weight = math.cos(math.pi * delta / 150) ** 2
                    dx += shift[0] * weight
                    dz += shift[1] * weight
            if dx * dx + dz * dz < .000001:
                return base
            target = base[0] + dx, base[1] + dz
            if safe.covers(LineString([base, target])):
                return target
            low, high = 0., 1.
            for _ in range(18):
                mid = (low + high) / 2
                q = base[0] + dx * mid, base[1] + dz * mid
                if safe.covers(LineString([base, q])):
                    low = mid
                else:
                    high = mid
            return base[0] + dx * low, base[1] + dz * low

        keys = sorted(samples)
        points = []
        for distance in keys:
            p = deformed(distance) if kind != 'Tram' else samples[distance]
            if not points or math.dist(points[-1][1], p) > .011:
                points.append((distance, p))
        if kind != 'Tram':
            drive_safe = asphalt.buffer(-5.1).buffer(.002)
            for _ in range(14):
                revised, changed = [points[0]], False
                for (da, a), (db, b) in zip(points, points[1:]):
                    if not drive_safe.covers(LineString([a, b])) and db - da > .1:
                        middle = (da + db) / 2
                        revised.append((middle, deformed(middle)))
                        changed = True
                    revised.append((db, b))
                points = revised
                if not changed:
                    break
        points = [p for _, p in points]
        points[-1] = points[0]
        curve = LineString(points).simplify(.035)
        points = [[round(v, 4) for v in p] for p in curve.coords]
        # A rounded junction can shorten the approach to a nearby bay. Its
        # scheduled dwell must be on the resulting lane, not the old miter.
        for stop in stops_out:
            if stop['kind'] == kind:
                at = curve.project(Point(stop['routePosition'][0], stop['routePosition'][2]))
                q = curve.interpolate(at)
                dx, dz = tangent(curve, at)
                stop['routePosition'] = [q.x, 0, q.y]
                stop['direction'] = [dx, 0, dz]
        assert len(points) <= 512, (kind, len(points))
        if kind != 'Tram':
            outside = curve.difference(asphalt.buffer(.01))
            assert outside.length < .01, (kind, 'Turn leaves asphalt', str(outside))
        poles = [Point(p['position'][0], p['position'][2]) for p in inventory['primitives'] if p['name'] == 'SignalPole']
        audit[kind] = {'turns': radii, 'minimumSignalPoleDistance': round(min(curve.distance(p) for p in poles), 3)}
        routes[kind] = {'points': points, 'fleet': itinerary['fleet']}
    return routes, stops_out, audit
