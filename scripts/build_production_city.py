#!/usr/bin/env python3
"""Deterministic Goal8 author layout; data only, never evidence of runtime readiness.

The accepted core is referenced, not copied or scaled. Existing asset families are
explicit authoring slots awaiting the production art pass. Run with Python 3.9+.
"""
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CORE = json.loads((ROOT / "assets/plans/goal52-city.json").read_text())
MIN, MAX = [-1120, -510], [1120, 1292]
ROADS, BUILDINGS, STOPS = [], [], []
ROAD_KEYS = set()


def rpoint(p):
    return [round(p[0], 4), round(p[1], 4)]


def project(p, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = max(0, min(1, ((p[0]-a[0])*dx+(p[1]-a[1])*dz)/(dx*dx+dz*dz)))
    q = [a[0]+dx*t, a[1]+dz*t]
    return q, math.dist(p, q), t


def intersection(a, b, c, d):
    ax, az, bx, bz = b[0]-a[0], b[1]-a[1], d[0]-c[0], d[1]-c[1]
    det = ax*bz-az*bx
    if abs(det) < 1e-8:
        return None
    cx, cz = c[0]-a[0], c[1]-a[1]
    t, u = (cx*bz-cz*bx)/det, (cx*az-cz*ax)/det
    return [a[0]+t*ax, a[1]+t*az] if -1e-7 <= t <= 1+1e-7 and -1e-7 <= u <= 1+1e-7 else None


def segment_hits_box(a, b, rect):
    lo, hi = 0, 1
    for axis in range(2):
        delta = b[axis]-a[axis]
        if abs(delta) < 1e-9:
            if not rect[axis] <= a[axis] <= rect[axis+2]:
                return False
        else:
            u, v = (rect[axis]-a[axis])/delta, (rect[axis+2]-a[axis])/delta
            lo, hi = max(lo, min(u, v)), min(hi, max(u, v))
            if lo > hi:
                return False
    return True


def footprint(b):
    yaw = math.radians(b["Yaw"])
    w = abs(b["W"]*math.cos(yaw))+abs(b["D"]*math.sin(yaw))
    d = abs(b["D"]*math.cos(yaw))+abs(b["W"]*math.sin(yaw))
    return [b["X"]-w/2, b["Z"]-d/2, b["X"]+w/2, b["Z"]+d/2]


def rounded_rect(x0, z0, x1, z1, radius):
    """Clockwise closed route, sampled true circular corners, <=7.5deg steps."""
    assert x1-x0 > 2*radius and z1-z0 > 2*radius
    corners = [(x1-radius, z0+radius, -90), (x1-radius, z1-radius, 0),
               (x0+radius, z1-radius, 90), (x0+radius, z0+radius, 180)]
    path = [[x0+radius, z0]]
    for x, z, degrees in corners:
        first = [x+radius*math.cos(math.radians(degrees)), z+radius*math.sin(math.radians(degrees))]
        previous = path[-1]
        steps = max(1, math.ceil(math.dist(previous, first)/40))
        for i in range(1, steps+1):
            path.append([previous[0]+(first[0]-previous[0])*i/steps,
                         previous[1]+(first[1]-previous[1])*i/steps])
        for i in range(1, 13):
            angle = math.radians(degrees+i*7.5)
            path.append([x+radius*math.cos(angle), z+radius*math.sin(angle)])
    path[-1] = path[0][:]
    return [rpoint(p) for p in path]


def add_road(name, a, b, width=40, sidewalk=8, kind="Street"):
    if math.dist(a, b) < .01:
        return
    key = tuple(sorted((tuple(rpoint(a)), tuple(rpoint(b)))))
    assert key not in ROAD_KEYS, ("Duplicate production road", name, a, b)
    ROAD_KEYS.add(key)
    ROADS.append(dict(Id="G8Road%03d" % (len(ROADS)+1), Name=name,
                      A=rpoint(a), B=rpoint(b), Width=width, SidewalkWidth=sidewalk,
                      Kind=kind, Grade=0))


def add_path(name, points, width=40, sidewalk=8, kind="Street", skip_core_top=False):
    for a, b in zip(points, points[1:]):
        # The core has an existing road along Z270. Split before skipping: never
        # lay a second asphalt/collision surface across that accepted segment.
        if skip_core_top and abs(a[1]-270) < .01 and abs(b[1]-270) < .01:
            cuts = sorted(set([a[0], b[0]]+[x for x in (-510, 530) if min(a[0], b[0]) < x < max(a[0], b[0])]))
            for x0, x1 in zip(cuts, cuts[1:]):
                if (x0+x1)/2 < -510 or (x0+x1)/2 > 530:
                    add_road(name, [x0, 270], [x1, 270], width, sidewalk, kind)
        else:
            add_road(name, a, b, width, sidewalk, kind)


bus = rounded_rect(-690, 270, 730, 1180, 70)
trolley = rounded_rect(-690, 270, 730, 820, 70)
tram = rounded_rect(-850, 600, 555, 1140, 90)
add_path("Южное городское кольцо", bus, skip_core_top=True)
# Trolley shares the existing ring's top/vertical sides; only its new southern
# turning connections and cross street are additional road geometry.
for a, b in zip(trolley, trolley[1:]):
    if min(a[1], b[1]) >= 750:
        add_road("Южный проспект", a, b)
add_path("Западная промышленная", [[-1080, -180], [-1080, 1180]], 28, 6)
add_path("Восточная улица", [[1030, -180], [1030, 1180]], 28, 6)
for z in (400, 570, 950):
    add_road("Западный поперечный проезд", [-1080, z], [-690, z], 28, 6)
for z in (500, 850):
    add_road("Восточный поперечный проезд", [730, z], [1030, z], 28, 6)
add_road("Западный южный выезд", [-1080, 1180], [-620, 1180], 28, 6)
add_road("Восточный южный выезд", [660, 1180], [1030, 1180], 28, 6)
add_road("Общественный центр", [-690, 650], [730, 650], 36, 8)
for name, a, b in [
    # Keep the driveway clear of the Bus_Taxi platform at Z540.
    ("Таксопарк", [-690, 480], [-540, 480]),
    ("Таксопарк: подход к конторе", [-540, 480], [-540, 540]),
    ("Стройплощадка", [-690, 720], [-780, 720]),
    # Pass north of Tram_Industrial's full platform, then enter the yard.
    # The last short segment keeps parkingFrame's authored +/-X heading.
    ("Сортировочный комплекс", [-690, 830], [-900, 830]),
    ("Сортировочный комплекс: въезд", [-900, 830], [-900, 880]),
    ("Сортировочный комплекс: двор", [-900, 880], [-920, 880]),
    ("Ремонтная база", [-690, 1010], [-780, 1010]),
    ("Трамвайное депо", [-690, 1080], [-920, 1080]),
    ("Фургонная база", [730, 620], [772, 620]),
    ("Почта", [730, 780], [779, 780]),
    ("Автобаза", [730, 938], [682, 938]),
    ("Троллейбусное депо", [730, 1080], [792, 1080]),
]:
    add_road(name, a, b, 14 if name == "Автобаза" else 18,
             4 if name == "Автобаза" else 5, "Service")

SIZE = {b["Asset"]: (b["W"], b["D"], b["H"]) for b in CORE["Buildings"]}


def building(ident, asset, x, z, district, yaw=0, usage="Residential", title=None):
    w, d, h = SIZE[asset]
    BUILDINGS.append(dict(Id=ident, Asset=asset, X=x, Z=z, Yaw=yaw, W=w, D=d, H=h,
                          District=district, Usage=usage, Title=title or ident,
                          ArtStatus="ExistingFamilyPendingProductionOverhaul"))


# Authored service parcels. Reused assets are slots, not a claim of completed art.
for spec in [
    ("G8TaxiOffice", "CarShowroom", -540, 574, "South", 0, "Taxi", "Таксопарк Берег"),
    ("G8Construction", "FactoryHall", -780, 770, "Industrial", 0, "Construction", "Новый квартал"),
    ("G8Sanitation", "FactoryHall", -1005, 880, "Industrial", -90, "Sanitation", "Чистый город"),
    ("G8Mechanic", "CarShowroom", -780, 1045, "Industrial", 0, "Mechanic", "Ремонтная база"),
    ("G8TramDepot", "FactoryHall", -1005, 1080, "Industrial", -90, "Tram", "Трамвайное депо"),
    ("G8CarCourier", "FactoryHall", 820, 620, "NewBank", 90, "CarCourier", "Доставка на автомобиле"),
    ("G8Postal", "NeighborhoodMall", 820, 780, "NewBank", 90, "Postal", "Городская почта"),
    ("G8BusDepot", "FactoryHall", 630, 955, "South", -90, "Bus", "Автобусный парк"),
    ("G8TrolleyDepot", "FactoryHall", 840, 1080, "NewBank", 90, "Trolley", "Троллейбусный парк"),
    ("G8CivicHall", "HistoricCourt", -230, 710, "South", 0, "Civic", "МФЦ: паспорт горожанина"),
    ("G8BankOffice", "CarShowroom", -80, 710, "South", 0, "Bank", "Сбор: южное отделение"),
    ("G8SouthMarket", "NeighborhoodMall", 170, 710, "South", 0, "Retail", "Южный рынок"),
]:
    building(*spec)

# Small named streets, deliberate building fronts and open internal blocks.
for ident, asset, x, z, yaw in [
    ("G8WestMerchant", "HistoricCourt", -975, -120, 90),
    ("G8WestCorner", "BrickCourt", -975, 40, 90),
    ("G8WestFamily", "PrivateDuplex", -975, 200, 90),
    ("G8WestNorth", "PanelFive", -975, 345, 90),
    ("G8WestGarden", "PrivateDuplex", -975, 480, 90),
    ("G8WestRailHomes", "BrickCourt", -770, 455, -90),
    ("G8WestWorkshopHomes", "PanelFive", -770, 325, -90),
    ("G8IndustrialCorner", "BrickCourt", -975, 690, 90),
    ("G8EastMerchant", "HistoricCourt", 930, -120, -90),
    ("G8EastTransition", "BrickCourt", 930, 40, -90),
    ("G8EastPanel", "PanelNine", 930, 210, -90),
    ("G8EastParkTower", "ModernCourt", 930, 380, -90),
    ("G8EastMidrise", "ModernCourt", 850, 460, 0),
    ("G8EastGarden", "PanelFive", 930, 565, -90),
    ("G8EastPostalHomes", "ModernCourt", 950, 730, -90),
    ("G8EastSouth", "PanelNine", 930, 950, -90),
    ("G8EastCanalHomes", "BrickCourt", 950, 1100, -90),
    ("G8SouthCivicHomes", "HistoricCourt", -440, 735, 0),
    ("G8SouthLinden", "BrickCourt", -440, 900, 180),
    ("G8SouthSchoolHomes", "PanelFive", -240, 900, 180),
    ("G8SouthSquareWest", "HistoricCourt", -40, 900, 180),
    ("G8SouthSquareEast", "ModernCourt", 170, 900, 180),
    ("G8SouthParkTower", "ModernCourt", 380, 900, 180),
    ("G8SouthGardenWest", "PrivateDuplex", -400, 1060, 0),
    ("G8SouthGardenEast", "PrivateDuplex", -210, 1060, 0),
    ("G8SouthTerminus", "BrickCourt", 20, 1060, 0),
    ("G8SouthStation", "PanelFive", 230, 1060, 0),
    ("G8SouthTower", "PanelNine", 430, 1060, 0),
]:
    building(ident, asset, x, z, "Industrial" if x < -560 else "NewBank" if x > 560 else "South", yaw)

JOB_HUBS = {}
for ident, title, pos, level, vehicle in [
    ("MopedCourier", "Курьер на мопеде", CORE["Locations"]["Depot"], 1, "Moped"),
    ("Factory", "Завод", CORE["Locations"]["Factory"], 1, None),
    ("Construction", "Стройплощадка", [-780, 1, 720], 2, None),
    ("CarCourier", "Автокурьер", [760, 1, 620], 2, "DeliveryVan"),
    ("Sanitation", "Мусоровоз", [-920, 1, 880], 3, "RefuseTruck"),
    ("Taxi", "Такси", [-540, 1, 540], 3, "Taxi"),
    ("Bus", "Автобус", [680, 1, 940], 4, "Bus"),
    ("Postal", "Почта", [760, 1, 780], 4, None),
    ("Mechanic", "Механик", [-780, 1, 1010], 5, None),
    ("Tram", "Трамвай", [-920, 1, 1080], 6, "Tram"),
    ("Trolley", "Троллейбус", [780, 1, 1080], 6, "Trolley"),
]:
    JOB_HUBS[ident] = dict(Id=ident, Name=title, Position=pos, Level=level, Vehicle=vehicle)

# Keep triggers at their accepted coordinates. Physical cabinets are authored
# beside the driving corridor; the inner approach remains within the old10stud
# server range. Taxi's final connector is along Z, every other access along X.
for ident, hub in JOB_HUBS.items():
    if ident in ("MopedCourier", "Factory"):
        continue
    offset = [-8, 0, 0] if ident == "Taxi" else [0, 0, -10 if ident == "Bus" else -8]
    approach = [-6, 0, 0] if ident == "Taxi" else [0, 0, -8 if ident == "Bus" else -6]
    if ident == "CarCourier":
        # The road/Hub stay fixed.18 clips the existing11x16 loading sweep;
        #18.5 clears it while629.25 remains in BOTH actual10stud ranges.
        offset, approach = [0, 0, 18.5], [0, 0, 9.25]
    hub["TerminalOffset"] = offset
    hub["TerminalApproach"] = [a+b for a, b in zip(hub["Position"], approach)]

# Workpoints stay outside facade AABBs and the carriageways. The renderer owns
# visible tools/props and the server owns operation checks; coordinates are not
# evidence of working occupations on their own.
OCCUPATIONS = {
    "construction": dict(Hub=JOB_HUBS["Construction"]["Position"],
                         Materials=[-825, 1, 720], Assembly=[-825, 1, 755], Inspection=[-825, 1, 792]),
    "postal": dict(Hub=JOB_HUBS["Postal"]["Position"], Sorting=[780, 1, 748], Registry=[780, 1, 812],
                   Entrances=[[969, 1, 730], [949, 1, 380], [949, 1, 210]]),
    "mechanic": dict(Hub=JOB_HUBS["Mechanic"]["Position"], Diagnostic=[-824, 1, 1020],
                     Parts=[-824, 1, 1045], Repair=[-824, 1, 1068]),
}


def route(ident, title, points, targets, radius, speed):
    # Right-hand lane, not the road centre. Keep authored platform coordinates:
    # their offset below is reduced by the same lane displacement.
    drivable = ROADS + [dict(A=a, B=b, Width=r["Width"])
        for r in CORE["Roads"] if not r.get("Pedestrian")
        for a,b in zip(r["Points"],r["Points"][1:])]
    def lane_at(p):
        road = min(drivable, key=lambda r: project(p, r["A"], r["B"])[1])
        return road["Width"] / 4
    lane = ident != "Tram"
    if lane:
        shifted = []
        for i, p in enumerate(points):
            prev = points[i-1] if i else points[-2]
            nxt = points[i+1] if i+1 < len(points) else points[1]
            dx, dz = nxt[0]-prev[0], nxt[1]-prev[1]
            length = math.hypot(dx, dz)
            offset = lane_at(p)
            shifted.append([p[0]-dz/length*offset, p[1]+dx/length*offset])
        points = shifted
    distances, total = [0], 0
    for a, b in zip(points, points[1:]):
        total += math.dist(a, b)
        distances.append(total)
    projected = []
    for name, title_stop, target in targets:
        _, index, q, t = min((project(target, a, b)[1], i, project(target, a, b)[0], project(target, a, b)[2])
                              for i, (a, b) in enumerate(zip(points, points[1:])))
        along = distances[index]+math.dist(points[index], q)
        projected.append((along, name, title_stop, q, index))
    nodes = [(d, p, None) for d, p in zip(distances, points)]
    nodes += [(d, q, name) for d, name, _, q, _ in projected]
    nodes.sort(key=lambda row: row[0])
    revised, stop_indices = [], {}
    for _, q, name in nodes:
        if not revised or math.dist(revised[-1], q) > .001:
            revised.append(rpoint(q))
        if name:
            stop_indices[name] = len(revised)  # Lua-friendly 1-based indices.
    stop_ids = []
    for _, name, title_stop, q, index in sorted(projected):
        a, b = points[index:index+2]
        dx, dz = b[0]-a[0], b[1]-a[1]
        size = math.hypot(dx, dz)
        edge = 9 if ident == "Tram" else 24 - lane_at(q)
        curb = [q[0]-dz/size*edge, 1, q[1]+dx/size*edge]
        stop_id = ident+"_"+name
        stop_ids.append(stop_id)
        STOPS.append(dict(Id=stop_id, Name=title_stop, Route=ident, RoutePointIndex=stop_indices[name],
                          Position=[round(n, 4) for n in curb], RoutePosition=[q[0], .3, q[1]],
                          PlatformLength=70, PlatformWidth=8, DwellSeconds=8))
    return dict(Id=ident, Name=title, Points=revised, Stops=stop_ids,
                StopPointIndices=[stop_indices[x[1]] for x in sorted(projected)],
                Loop=True, CurveRadius=radius, MaxSpeedKmh=speed,
                LengthStuds=round(total, 3), TraversalStatus="LayoutOnlyNotEngineVerified")


ROUTES = {
    "Bus": route("Bus", "А1: вокзал — южный город", bus, [
        ("Station", "Вокзал", [82, 270]), ("NewBank", "Новый Берег", [730, 500]),
        ("Postal", "Городская почта", [730, 780]), ("Depot", "Автобусный парк", [730, 980]),
        ("SouthEast", "Южный парк", [420, 1180]), ("SouthCenter", "Южные кварталы", [-150, 1180]),
        ("Industrial", "Заводская слобода", [-690, 950]), ("Construction", "Стройплощадка", [-690, 720]),
        ("Taxi", "Таксопарк", [-690, 540]),
    ], 70, 40),
    "Trolley": route("Trolley", "Т1: вокзал — общественный центр", trolley, [
        ("Station", "Вокзал", [82, 270]), ("East", "Новый Берег", [730, 500]),
        ("Square", "Городская площадь", [400, 820]), ("Civic", "МФЦ и рынок", [-180, 820]),
        ("West", "Заводская слобода", [-690, 570]),
    ], 70, 35),
    "Tram": route("Tram", "Р1: южное трамвайное кольцо", tram, [
        ("Market", "Южный рынок", [170, 600]), ("NewBank", "Новый Берег", [555, 760]),
        ("Bus", "Пересадка: автобус", [555, 970]), ("SouthEast", "Южный сад", [300, 1140]),
        ("SouthWest", "Тихий квартал", [-260, 1140]), ("Depot", "Трамвайное депо", [-800, 1120]),
        ("Industrial", "Заводская слобода", [-850, 880]), ("Civic", "МФЦ", [-230, 600]),
    ], 90, 35),
}


def shore(x, coast):
    for a, b in zip(coast, coast[1:]):
        if x <= b[0]:
            return a[1]+(b[1]-a[1])*(x-a[0])/(b[0]-a[0])
    return coast[-1][1]


COAST = [[-1120, -500]]+CORE["Coast"]+[[1120, -340]]
LAND = []
for x in range(MIN[0], MAX[0], 20):
    north = round(max(shore(x, COAST), shore(x+20, COAST))+31, 4)
    if x < CORE["Min"][0] or x >= CORE["Max"][0]:
        LAND.append(dict(Id="Land%03d" % len(LAND), Min=[x, north], Max=[x+20, MAX[1]], Region="Extension", Render=True))
    else:
        LAND.append(dict(Id="Land%03d" % len(LAND), Min=[x, north], Max=[x+20, CORE["Max"][1]], Region="CoreReference", Render=False))
        LAND.append(dict(Id="Land%03d" % len(LAND), Min=[x, CORE["Max"][1]], Max=[x+20, MAX[1]], Region="Extension", Render=True))


def rect_union_area(rects):
    cuts = sorted({v for r in rects for v in (r["Min"][0], r["Max"][0])})
    area = 0
    for x0, x1 in zip(cuts, cuts[1:]):
        intervals = sorted((r["Min"][1], r["Max"][1]) for r in rects if r["Min"][0] <= x0 and r["Max"][0] >= x1)
        length, end = 0, -math.inf
        for a, b in intervals:
            length += max(0, b-max(a, end))
            end = max(end, b)
        area += (x1-x0)*length
    return area


OVERHEAD, POLES = [], []
for kind in ("Tram", "Trolley"):
    points = ROUTES[kind]["Points"]
    distance_since_pole = 1000
    for index, (a, b) in enumerate(zip(points, points[1:])):
        length = math.dist(a, b)
        OVERHEAD.append(dict(Id=kind+"Wire%03d" % index, Mode=kind, A=a, B=b, Height=20,
                             WireOffsets=[0] if kind == "Tram" else [-1.07, 1.07]))
        distance_since_pole += length
        if distance_since_pole >= 50:
            dx, dz = (b[0]-a[0])/length, (b[1]-a[1])/length
            POLES.append(dict(Id=kind+"Pole%03d" % index, Mode=kind,
                              Position=[round(a[0]-dz*27, 4), 0, round(a[1]+dx*27, 4)],
                              Height=22, WireHeight=20, Crossarm=30))
            distance_since_pole = 0

TRACKS = [dict(Id="Track%03d" % i, A=a, B=b, Gauge=5.44, RailTop=.3)
          for i, (a, b) in enumerate(zip(ROUTES["Tram"]["Points"], ROUTES["Tram"]["Points"][1:]))]
CROSSINGS = []
for road in ROADS:
    for track in TRACKS:
        p = intersection(road["A"], road["B"], track["A"], track["B"])
        if p and not any(math.dist(p, c["Position"]) < 3 for c in CROSSINGS):
            CROSSINGS.append(dict(Id="RailCrossing%02d" % (len(CROSSINGS)+1), Position=rpoint(p),
                                  RoadId=road["Id"], TrackId=track["Id"], Kind="FlushControlledRail",
                                  ClearWidth=road["Width"], ReservationRadius=30))

PARKING = [
    dict(Id="TaxiStaging", X=-575, Z=480, W=90, D=24, Access=[[-690,480],[-575,480]], Job="Taxi"),
    dict(Id="ConstructionStaging", X=-780, Z=720, W=70, D=26, Access=[[-690,720],[-780,720]], Job="Construction"),
    dict(Id="SanitationStaging", X=-920, Z=880, W=72, D=44, Access=[[-900,880],[-920,880]], Job="Sanitation"),
    dict(Id="CarCourierStaging", X=770, Z=620, W=38, D=44, Access=[[730,620],[770,620]], Job="CarCourier"),
    # One honest bay at the actual access; the old990 parcel overlapped the
    # Bus_Depot shelter.938 also leaves the visible bus envelope off its platform.
    dict(Id="BusStaging", X=682, Z=938, W=39, D=24, Access=[[730,938],[682,938]], Job="Bus"),
    dict(Id="MechanicStaging", X=-780, Z=1010, W=62, D=24, Access=[[-690,1010],[-780,1010]], Job="Mechanic"),
    dict(Id="PostalStaging", X=760, Z=780, W=40, D=40, Access=[[730,780],[760,780]], Job="Postal"),
    dict(Id="TramStaging", X=-920, Z=1080, W=64, D=110, Access=[[-690,1080],[-920,1080]], Job="Tram"),
    dict(Id="TrolleyStaging", X=780, Z=1080, W=44, D=80, Access=[[730,1080],[780,1080]], Job="Trolley"),
]


def validate_service_geometry():
    """Exact stop/pole/terminal boxes, not a whole-platform collision shortcut.

    Straight swept envelopes are a geometry gate, never a driving simulation.
    Keep the renderer literals guarded so a proxy edit cannot silently bypass it.
    """
    renderer = (ROOT/"src/server/world/ProductionDistrict.luau").read_text()
    for literal in ("Vector3.new(14.45, 6.8, 0.12)", "CFrame.new(0, 4.25, 2.295)",
                    "Vector3.new(0.12, 6.8, 4.675)", "side * 7.65",
                    "Vector3.new(2.1, 3.05, 1.4)", "pos + terminalOffset",
                    "Vector3.new(0.28, pole.Height, 0.28)"):
        assert literal in renderer, ("Service proxy contract changed", literal)
    shared_vehicle = (ROOT/"src/shared/vehicle/VehicleConfig.luau").read_text()
    service_vehicle = (ROOT/"src/server/vehicle/ServiceVehicleConfig.luau").read_text()
    assert "ChassisSize = Vector3.new(5.5, 1, 12)" in shared_vehicle
    assert "ChassisSize = Vector3.new(track - 1.2, 1, length - 2)" in service_vehicle
    assert "Envelope = Vector3.new(track + 1.2, 8, length)" in service_vehicle
    for literal in ('heavy("bus", "RouteBusBody", 620, 31, 20, 9.2, 1.5)',
                    'heavy("trolley", "ServiceTrolleyBody", 700, 31, 20, 9.2, 1.5)',
                    'heavy("sanitation", "ServiceRefuseBody", 680, 22, 11, 8.2, 1.6)'):
        assert literal in service_vehicle, ("Service vehicle geometry changed", literal)

    def dot(a, b):
        return a[0]*b[0]+a[1]*b[1]

    def unit(d):
        n = math.hypot(*d)
        assert n > .001
        return [d[0]/n, d[1]/n]

    def box(name, p, right, back, width, length, ymin, ymax):
        return dict(Name=name, P=p, R=right, B=back, H=[width/2, length/2], Y=[ymin, ymax])

    def overlaps(a, b, vertical=True):
        if vertical and min(a["Y"][1], b["Y"][1])-max(a["Y"][0], b["Y"][0]) <= .00001:
            return False
        delta = [a["P"][0]-b["P"][0], a["P"][1]-b["P"][1]]
        for axis in (a["R"], a["B"], b["R"], b["B"]):
            reach = sum(q["H"][i]*abs(dot(q[k], axis))
                        for q in (a, b) for i, k in enumerate(("R", "B")))
            if reach-abs(dot(delta, axis)) <= .00001:
                return False
        return True

    hard, foot = [], []
    for stop in STOPS:
        p = [stop["Position"][0], stop["Position"][2]]
        q = [stop["RoutePosition"][0], stop["RoutePosition"][2]]
        forward = unit([q[0]-p[0], q[1]-p[1]])
        right, back = [-forward[1], forward[0]], [-forward[0], -forward[1]]
        def at(name, x, z, width, depth, y0, y1):
            return box(stop["Id"]+name, [p[i]+right[i]*x+back[i]*z for i in range(2)],
                       right, back, width, depth, y0, y1)
        hard.append(at("/RearGlass", 0, 6.295, 14.45, .12, 1.07, 7.87))
        for side in (-1, 1):
            hard.append(at("/SideGlass"+str(side), side*7.65, 4, .12, 4.675, 1.07, 7.87))
        foot.extend((at("/Platform", 0, 0, stop["PlatformLength"], stop["PlatformWidth"], .06, .22),
                     at("/ShelterPad", 0, 4, 23, 8, .06, .22)))
    for pole in POLES:
        p = pole["Position"]
        hard.append(box(pole["Id"], [p[0], p[2]], [1, 0], [0, 1], .28, .28, p[1], p[1]+pole["Height"]))
    for name, hub in JOB_HUBS.items():
        if name in ("MopedCourier", "Factory"):
            continue
        offset = hub["TerminalOffset"]
        p, a = hub["Position"], hub["TerminalApproach"]
        lateral = abs(offset[0]) if name == "Taxi" else abs(offset[2])
        required = 5.2+.7+1 if name in ("Bus", "Trolley") else 4.7+.7+1 if name == "Sanitation" else 4+1.05+1
        assert lateral >= required, ("Terminal driving clearance", name)
        assert math.dist(p, a) <= (9.25 if name == "CarCourier" else 8), ("Approach outside unchanged10stud trigger", name)
        hard.append(box(name+"/OfficeTerminal", [p[0]+offset[0], p[2]+offset[2]], [1, 0], [0, 1],
                        2.1, 1.4, p[1]-.785, p[1]+2.265))

    # [visual envelope width, physical chassis width/length, nominal root height]
    vehicles = dict(Taxi=(8, 5.5, 12, 2.83), CarCourier=(8, 5.5, 12, 2.83),
                    Sanitation=(9.4, 7, 20, 2.93), Bus=(10.4, 8, 29, 2.83),
                    Trolley=(10.4, 8, 29, 2.83), Generic=(8, 5.5, 12, 2.83))
    names = {"Таксопарк": "Taxi", "Таксопарк: подход к конторе": "Taxi",
             "Сортировочный комплекс": "Sanitation", "Сортировочный комплекс: въезд": "Sanitation",
             "Сортировочный комплекс: двор": "Sanitation", "Фургонная база": "CarCourier",
             "Автобаза": "Bus", "Троллейбусное депо": "Trolley"}
    def sweep(a, b, kind, envelope=True):
        visual, physical, length, height = vehicles[kind]
        direction = unit([b[0]-a[0], b[1]-a[1]])
        return box(kind, [(a[i]+b[i])/2 for i in range(2)], [-direction[1], direction[0]], direction,
                   visual if envelope else physical, math.dist(a, b)+length, height-.5, height+.5)

    roads = [r for r in ROADS if r["Kind"] == "Service"]
    for r in roads:
        shape = sweep(r["A"], r["B"], names.get(r["Name"], "Generic"))
        assert not [b["Name"] for b in hard if overlaps(shape, b)], ("Service hard collider", r["Name"], [b["Name"] for b in hard if overlaps(shape, b)])
        assert not [b["Name"] for b in foot if overlaps(shape, b, False)], ("Service pedestrian intrusion", r["Name"])
    capacity = {}
    for p in PARKING:
        a, b = p["Access"]
        assert any(project(a, r["A"], r["B"])[1] < .01 and project(b, r["A"], r["B"])[1] < .01 for r in roads), ("Access does not match service road", p["Id"])
        shape = sweep(a, b, p["Job"] if p["Job"] in vehicles else "Generic")
        assert not [v["Name"] for v in hard if overlaps(shape, v)], ("Parking access collider", p["Id"])
        pad = box(p["Id"], [p["X"], p["Z"]], [1, 0], [0, 1], p["W"], p["D"], .04, .18)
        assert not [v["Name"] for v in foot if overlaps(pad, v, False)], ("Parking pedestrian intrusion", p["Id"])
        rect = [p["X"]-p["W"]/2, p["Z"]-p["D"]/2, p["X"]+p["W"]/2, p["Z"]+p["D"]/2]
        for building_row in CORE["Buildings"]+BUILDINGS:
            rb = footprint(building_row)
            assert min(rect[2], rb[2])-max(rect[0], rb[0]) <= .01 or min(rect[3], rb[3])-max(rect[1], rb[1]) <= .01, ("Parking building overlap", p["Id"], building_row["Id"])
        if p["Job"] not in vehicles:
            continue  # Tram staging has no rail spur; other jobs have no fleet bay.
        visual, physical, length, height = vehicles[p["Job"]]
        pitchx, pitchz = visual+4, (16 if p["Job"] in ("Taxi", "CarCourier") else 22 if p["Job"] == "Sanitation" else 31)+4
        columns, rows = math.floor((p["D"]-4)/pitchx), math.floor((p["W"]-4)/pitchz)
        direction = unit([a[0]-p["X"], a[1]-p["Z"]])
        right, back = [-direction[1], direction[0]], [-direction[0], -direction[1]]
        assert abs(direction[1]) < .001
        capacity[p["Job"]] = columns*rows
        for i in range(columns*rows):
            x, z = (i % columns-(columns-1)/2)*pitchx, (i//columns-(rows-1)/2)*pitchz
            center = [p["X"]+right[0]*x+back[0]*z, p["Z"]+right[1]*x+back[1]*z]
            shape = box(str(i), center, right, back, physical, length, height-.5, height+.5)
            assert not [v["Name"] for v in hard if overlaps(shape, v)], ("Parking slot collider", p["Id"], i)

    # Native CarCourier return hit: preserve the visible physical cabinet,
    # move only this authored office, and protect the existing loading dogleg.
    # These are static nominal boxes, not new engine/vehicle acceptance.
    car_hub = JOB_HUBS["CarCourier"]
    assert car_hub["Position"] == [760, 1, 620]
    assert car_hub["TerminalOffset"] == [0, 0, 18.5]
    assert car_hub["TerminalApproach"] == [760, 1, 629.25]
    road = next(r for r in ROADS if r["Id"] == "G8Road202")
    assert road["A"] == [730, 620] and road["B"] == [772, 620] and road["Width"] == 18
    actor, proxy = [760, 3.4043, 629.25], [760, 1.74, 638.5]
    assert math.dist(actor, car_hub["Position"]) < 10 and math.dist(actor, proxy) < 10, "Actual-height10stud zones do not overlap"
    points = [[770, 632], [748, 632]]
    for degrees in range(105, 181, 15):
        angle = math.radians(degrees)
        points.append([748+12*math.cos(angle), 620+12*math.sin(angle)])
    points.append([736, 616])
    for degrees in range(195, 271, 15):
        angle = math.radians(degrees)
        points.append([748+12*math.cos(angle), 616+12*math.sin(angle)])
    points.append([771, 604])
    lengths = [0]
    for a, b in zip(points, points[1:]):
        lengths.append(lengths[-1]+math.dist(a, b))
    loading = []
    for step in range(math.ceil(lengths[-1])+1):
        distance = min(step, lengths[-1])
        for i in range(1, len(points)):
            if distance <= lengths[i] or i == len(points)-1:
                a, b = points[i-1], points[i]
                forward = unit([b[k]-a[k] for k in range(2)])
                t = max(0, min(1, (distance-lengths[i-1])/math.dist(a, b)))
                center = [a[k]+(b[k]-a[k])*t for k in range(2)]
                loading.append(box("NominalLoading", center, [-forward[1], forward[0]], forward, 11, 16, 2.33, 5.33))
                break
    assert len(loading) == 88
    direction = unit([.9212744832038879, -.38891205191612244])
    center = [748.1123046875+direction[0]*10.5, 620.0496826171875+direction[1]*10.5]
    sensor = box("SavedReturnUprightSensor", center, [-direction[1], direction[0]], direction, 8.5, 5, 2.3299875259, 5.3299875259)
    def office(z):
        return box("CarCourierOffice", [760, z], [1, 0], [0, 1], 2.1, 1.4, .215, 3.265)
    assert overlaps(sensor, office(612)), "Recorded original return blocker negative control lost"
    assert not any(overlaps(q, office(612)) for q in loading)
    assert sum(overlaps(q, office(638)) for q in loading) == 19, "Unsafe+18 loading control lost"
    assert not overlaps(sensor, office(638))
    assert not overlaps(sensor, office(638.5)) and not any(overlaps(q, office(638.5)) for q in loading), "Authored office blocks return/loading"

    old = sweep([-690, 540], [-540, 540], "Taxi")
    assert any(v["Name"] == "Bus_Taxi/RearGlass" and overlaps(old, v) for v in hard), "Old native Taxi blocker regression lost"
    negative = sweep([-690, 515], [-540, 515], "Taxi")
    assert not any(v["Name"].startswith("Bus_Taxi/") and overlaps(negative, v) for v in hard)
    assert any(v["Name"] == "Bus_Taxi/Platform" and overlaps(negative, v, False) for v in foot), "Platform-only negative control lost"
    return dict(ServiceRoads=len(roads), ParkingAreas=len(PARKING), PhysicalProxyBoxes=len(hard),
                Capacities=capacity, OldTaxiRejected=True, PlatformOnlyDistinguished=True,
                CarCourierOldReturnRejected=True, CarCourierPlus18Rejected=True, CarCourierOfficeBothDirectionsClear=True)


def validate():
    assets = {a["name"] for a in json.loads((ROOT/"assets/exports/manifest.json").read_text())["assets"]}
    all_buildings = CORE["Buildings"]+BUILDINGS
    for i, b in enumerate(all_buildings):
        box = footprint(b)
        if i >= len(CORE["Buildings"]):
            assert b["Asset"] in assets, b["Asset"]
            assert box[0] >= MIN[0] and box[2] <= MAX[0] and box[1] >= MIN[1] and box[3] <= MAX[1], ("Bounds", b["Id"])
            for other in all_buildings[:i]:
                bb = footprint(other)
                assert min(box[2],bb[2])-max(box[0],bb[0]) <= .1 or min(box[3],bb[3])-max(box[1],bb[1]) <= .1, ("Building overlap",b["Id"],other["Id"])
        for road in ROADS:
            margin = road["Width"]/2+road["SidewalkWidth"]+1
            inflated = [box[0]-margin,box[1]-margin,box[2]+margin,box[3]+margin]
            assert not segment_hits_box(road["A"],road["B"],inflated), ("Road clearance",b["Id"],road["Name"],road["Id"])
        if i >= len(CORE["Buildings"]):
            for track in TRACKS:
                inflated = [box[0]-7,box[1]-7,box[2]+7,box[3]+7]
                assert not segment_hits_box(track["A"],track["B"],inflated), ("Track clearance",b["Id"],track["Id"])
    for name, service in JOB_HUBS.items():
        if name in ("MopedCourier", "Factory"):
            continue
        p = [service["Position"][0], service["Position"][2]]
        assert any(project(p, road["A"], road["B"])[1] <= 35 for road in ROADS), ("Hub access", name)
    workpoints = []
    for job, stations in OCCUPATIONS.items():
        for station, position in stations.items():
            if station == "Hub":
                continue
            for xyz in position if station == "Entrances" else [position]:
                workpoints.append((job+":"+station, [xyz[0], xyz[2]]))
    for name, p in workpoints:
        for b in all_buildings:
            box = footprint(b)
            assert not box[0]-2 <= p[0] <= box[2]+2 or not box[1]-2 <= p[1] <= box[3]+2, ("Workpoint inside facade",name,b["Id"])
        for road in ROADS:
            assert project(p, road["A"], road["B"])[1] > road["Width"]/2+1, ("Workpoint in carriageway",name,road["Id"])
        for track in TRACKS:
            assert project(p, track["A"], track["B"])[1] > 7, ("Workpoint on tram line",name,track["Id"])
    for ident, transit in ROUTES.items():
        assert transit["Points"][0] == transit["Points"][-1], ("Route must close",ident)
        assert transit["CurveRadius"] >= 60
        assert len(transit["Stops"]) >= 5
        for stop in (s for s in STOPS if s["Route"] == ident):
            assert transit["Points"][stop["RoutePointIndex"]-1] == rpoint([stop["RoutePosition"][0],stop["RoutePosition"][2]])
        if ident != "Tram":
            for p in transit["Points"]:
                new_near = min(project(p,r["A"],r["B"])[1] for r in ROADS)
                old_near = min(project(p,a,b)[1] for r in CORE["Roads"] for a,b in zip(r["Points"],r["Points"][1:]))
                assert min(new_near,old_near) < 13, ("Transit off road",ident,p)
                drivable = ROADS + [dict(A=a, B=b, Width=r["Width"])
                    for r in CORE["Roads"] if not r.get("Pedestrian")
                    for a,b in zip(r["Points"],r["Points"][1:])]
                assert any(project(p,r["A"],r["B"])[1]+5.2 <= r["Width"]/2
                           for r in drivable), ("Transit envelope outside road",ident,p)
    # Every added road component touches the accepted road graph. Segment
    # intersections count as junctions, not just coincident authored endpoints.
    segments = ROADS+[dict(A=a,B=b,Core=True) for r in CORE["Roads"] for a,b in zip(r["Points"],r["Points"][1:])]
    connected = {i for i,s in enumerate(segments) if s.get("Core")}
    changed = True
    while changed:
        changed = False
        for i,s in enumerate(segments):
            if i in connected:
                continue
            for k in list(connected):
                t = segments[k]
                if intersection(s["A"],s["B"],t["A"],t["B"]) or min(project(p,t["A"],t["B"])[1] for p in (s["A"],s["B"])) < .01:
                    connected.add(i)
                    changed = True
                    break
    assert len(connected) == len(segments), ("Disconnected roads", [segments[i].get("Id") for i in range(len(segments)) if i not in connected])
    validate_service_geometry()
    return len(connected)


def main():
    reachable = validate()
    before_land = rect_union_area([r for r in LAND if not r["Render"]])
    after_land = rect_union_area(LAND)
    core_area = (CORE["Max"][0]-CORE["Min"][0])*(CORE["Max"][1]-CORE["Min"][1])
    area = (MAX[0]-MIN[0])*(MAX[1]-MIN[1])
    assert 3 <= area/core_area <= 4 and 3 <= after_land/before_land <= 4
    data = dict(Revision="Goal8ProductionLayout_v1", Status="LayoutDataNotRuntimeAcceptance",
                CoreSource="assets/plans/goal52-city.json", CoreRevision=CORE["Revision"],
                Min=MIN, Max=MAX, CoreMin=CORE["Min"], CoreMax=CORE["Max"],
                Coast=COAST, LandRects=LAND, Roads=ROADS, Buildings=BUILDINGS,
                JobHubs=JOB_HUBS, Occupations=OCCUPATIONS, ParkingAreas=PARKING, Routes=ROUTES, Stops=STOPS,
                TramTracks=TRACKS, Crossings=CROSSINGS, OverheadSegments=OVERHEAD, OverheadPoles=POLES,
                CivicHubs=dict(Passport=dict(Name="МФЦ: паспорт",Position=[15,1,385]),
                               Bank=dict(Name="Сбор",Position=[-58,1,125]),
                               PhoneShop=dict(Name="Связист",Position=[403,1,99])),
                CivicSatelliteHubs=dict(Passport=dict(Name="Южный МФЦ",Position=[-230,1,682]),
                                        Bank=dict(Name="Южное отделение банка",Position=[-80,1,682])),
                Districts=[dict(Id="Industrial",Name="Заводская слобода",Position=[-900,0,700]),
                           dict(Id="NewBank",Name="Новый Берег",Position=[900,0,700]),
                           dict(Id="South",Name="Южные кварталы",Position=[0,0,900])],
                Metrics=dict(CoreBoundsAreaStud2=core_area,BoundsAreaStud2=area,BoundsAreaMultiplier=area/core_area,
                             CoreDryLandUnionStud2=round(before_land,4),DryLandUnionStud2=round(after_land,4),
                             DryLandMultiplier=after_land/before_land,NewRoadLengthStuds=round(sum(math.dist(r["A"],r["B"]) for r in ROADS),3),
                             NewBuildings=len(BUILDINGS),NewJobHubs=len(JOB_HUBS),TransitStops=len(STOPS),
                             ConnectedRoadSegmentsIncludingCore=reachable,
                             ServiceAccessGeometry=validate_service_geometry(),
                             Validation="Static AABB/road/track clearance, connected road graph, route-on-road, stop indices; engine unverified"))
    (ROOT/"assets/plans/goal8-city.json").write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n")
    encoded = json.dumps(data,ensure_ascii=False,separators=(",",":"))
    (ROOT/"src/shared/world/ProductionLayout.luau").write_text(
        '--!strict\n\n-- Generated by scripts/build_production_city.py; layout data only.\nreturn game:GetService("HttpService"):JSONDecode(\n\t[==['+encoded+']==]\n)\n')
    write_overview(data)
    print(json.dumps(data["Metrics"],ensure_ascii=False,indent=2))


def write_overview(data):
    """Reviewable authored plan, not a render or a screenshot of the game."""
    from html import escape
    width, height, pad = 1360, 1140, 46
    scale = min((width-2*pad)/(MAX[0]-MIN[0]), (height-2*pad)/(MAX[1]-MIN[1]))
    def xy(p):
        return pad+(p[0]-MIN[0])*scale, pad+(p[1]-MIN[1])*scale
    items = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">',
             '<rect width="100%" height="100%" fill="#183239"/>',
             '<style>text{font-family:Arial,sans-serif;fill:#f5efda} .small{font-size:11px}</style>',
             '<text x="46" y="24" font-size="18">GOAL8 — АВТОРСКИЙ ПЛАН / НЕ ГОТОВАЯ СЦЕНА</text>']
    for rect in LAND:
        x, y = xy(rect["Min"])
        w, d = (rect["Max"][0]-rect["Min"][0])*scale, (rect["Max"][1]-rect["Min"][1])*scale
        items.append(f'<rect x="{x:.2f}" y="{y:.2f}" width="{w:.2f}" height="{d:.2f}" fill="{"#64715b" if rect["Render"] else "#7b8567"}"/>')
    for b in CORE["Buildings"]+BUILDINGS:
        box = footprint(b)
        x, y = xy(box[:2])
        color = "#d2baa0" if b in BUILDINGS else "#a2a58b"
        items.append(f'<rect x="{x:.2f}" y="{y:.2f}" width="{(box[2]-box[0])*scale:.2f}" height="{(box[3]-box[1])*scale:.2f}" fill="{color}" stroke="#3b443e" stroke-width=".6"/>')
    old_segments = [dict(A=a,B=b,Width=r["Width"]) for r in CORE["Roads"] for a,b in zip(r["Points"],r["Points"][1:])]
    for road in old_segments+ROADS:
        a, b = xy(road["A"]), xy(road["B"])
        items.append(f'<path d="M{a[0]:.2f},{a[1]:.2f} L{b[0]:.2f},{b[1]:.2f}" stroke="#344449" stroke-width="{road["Width"]*scale:.2f}" fill="none"/>')
    colors = dict(Bus="#70c9ec", Trolley="#f0ad54", Tram="#d6a6e9")
    for name, transit in ROUTES.items():
        points = " ".join(f"{xy(p)[0]:.2f},{xy(p)[1]:.2f}" for p in transit["Points"])
        items.append(f'<polyline points="{points}" fill="none" stroke="{colors[name]}" stroke-width="3"/>')
    for stop in STOPS:
        x, y = xy([stop["RoutePosition"][0],stop["RoutePosition"][2]])
        items.append(f'<circle cx="{x:.2f}" cy="{y:.2f}" r="4" fill="{colors[stop["Route"]]}" stroke="#172d34"/>')
    for name, hub in JOB_HUBS.items():
        x, y = xy([hub["Position"][0],hub["Position"][2]])
        items.append(f'<circle cx="{x:.2f}" cy="{y:.2f}" r="6" fill="#f6d36c" stroke="#172d34"/>')
        items.append(f'<text class="small" x="{x+9:.2f}" y="{y-8:.2f}">{escape(hub["Name"])}</text>')
    items += ['<text x="46" y="1104" font-size="14">Границы:3.499× / сухая площадь:3.647× /40 новых зданий-слотов /11 служб /22 остановки</text>',
              '<text x="46" y="1125" font-size="12">Голубой:автобус • Оранжевый:троллейбус • Сиреневый:трамвай • Исходное ядро сохранено</text>', '</svg>']
    (ROOT/"assets/plans/goal8-layout.svg").write_text("\n".join(items)+"\n")


if __name__ == "__main__":
    main()
