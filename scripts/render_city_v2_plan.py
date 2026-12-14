#!/usr/bin/env python3
"""Authoring diagram only; does not change runtime geography or player profiles."""
from pathlib import Path
from html import escape
from math import hypot, sin, cos, radians
import json

ROOT = Path(__file__).resolve().parents[1]
SCALE = 0.26
SVG = []

LAYOUT = json.loads((ROOT/'assets/city-v2/layout.json').read_text())
ROAD = {r['id']:r['points'] for r in LAYOUT['roads']}
RING,S1,S2,S3,S4,S5,S6 = [ROAD[k] for k in ('A0','S1','S2','S3','S4','S5','S6')]
DIRT = LAYOUT['dirt'][0]['points']
HIGHWAY,FUEL = ROAD['H1'],ROAD['FuelAccess']
BUS,TROLLEY,TRAM = [LAYOUT['routes'][k]['points'] for k in ('Bus','Trolley','Tram')]
PLACES = [(p['id'],p['name'],p['position']) for p in LAYOUT['places']]
CLUSTER = LAYOUT['cluster']
CLUSTER_PLACES = []
for site in CLUSTER['sites']:
    yaw = radians(site['yaw'])
    depth = -site['size'][2]/2-3
    entry = [site['center'][0]+sin(yaw)*depth, site['center'][2]+cos(yaw)*depth]
    id_, title = {'Station':('01','Вокзал'), 'Passport':('П','Паспорт'), 'Bank':('02','Банк'), 'PhoneShop':('03','Телефон'), 'Depot':('04','Курьер')}[site['id']]
    CLUSTER_PLACES.append((id_, title, entry))
    if id_ != 'П':
        index = next(i for i, p in enumerate(PLACES) if p[0] == id_)
        PLACES[index] = (id_, title, entry)


def length(path):
    return sum(hypot(b[0]-a[0], b[1]-a[1]) for a, b in zip(path, path[1:]))


def sample(path, distance):
    for a, b in zip(path, path[1:]):
        size = hypot(b[0]-a[0], b[1]-a[1])
        if distance <= size:
            return (a[0]+(b[0]-a[0])*distance/size, a[1]+(b[1]-a[1])*distance/size)
        distance -= size
    return path[-1]


def xy(point):
    return (70+(point[0]+2200)*SCALE, 190+(point[1]+1500)*SCALE)


def add(value):
    SVG.append(value)


def text(x, y, value, size=18, fill='#233C50', weight=400, anchor='start'):
    add(f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" fill="{fill}" font-weight="{weight}" text-anchor="{anchor}">{escape(value)}</text>')


def box(x, y, w, h, fill, stroke='none', radius=10):
    add(f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{radius}" fill="{fill}" stroke="{stroke}"/>')


def poly(points, color, width, dash='', offset=(0, 0)):
    coords = ' '.join(f'{x:.1f},{y:.1f}' for x, y in map(xy, points))
    add(f'<polyline points="{coords}" transform="translate({offset[0]} {offset[1]})" fill="none" stroke="{color}" stroke-width="{width}" stroke-linejoin="round" stroke-linecap="round"'+(f' stroke-dasharray="{dash}"' if dash else '')+'/>')


def polygon(points, fill):
    add('<polygon points="'+' '.join(f'{x:.1f},{y:.1f}' for x, y in map(xy, points))+f'" fill="{fill}"/>')


def label(point, value, size=17, color='#233C50'):
    text(*xy(point), value, size, color, 750)


def mark(point, value, fill='#234A6B', radius=10):
    x, y = xy(point)
    add(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{radius}" fill="{fill}" stroke="#FFF" stroke-width="1.8"/>')
    text(x, y+4, value, 11, '#FFF', 800, 'middle')


def draw():
    SVG.clear()
    add('<svg xmlns="http://www.w3.org/2000/svg" width="1800" height="1500" viewBox="0 0 1800 1500" role="img" aria-labelledby="title desc">')
    add('<title id="title">Самара RP — компактный город V2, поправки Claude</title><desc id="desc">Мир 4400 на 3000 stud, кольцо A0 3200 на 2000. Естественные кварталы, диагональный проспект, дуга Волги и компактная площадь новичка. 11 остановок на каждую из трёх линий, все 22 прежних ID сохранены. Дорожный этап Б запечён отдельно от действующей игры.</desc>')
    add('<defs><pattern id="water" width="50" height="24" patternUnits="userSpaceOnUse"><rect width="50" height="24" fill="#C7E1EE"/><path d="M0 12Q12 4 25 12T50 12" fill="none" stroke="#A5CDDF" stroke-width="1.4"/></pattern></defs><g font-family="Arial, Helvetica, sans-serif">')
    box(0, 0, 1800, 1500, '#F5F6F0', radius=0)
    text(70, 65, 'САМАРА RP / ГОРОД V2', 38, weight=850)
    text(72, 103, 'Дороги Б + кластер новичка В · layout.json · 02.11.2026', 20, '#536B78')
    box(1260, 35, 470, 65, '#FFF0D1', '#DDBB74')
    text(1495, 76, 'В: КЛАСТЕР НА РЕВЬЮ', 21, '#7F581E', 800, 'middle')
    text(70, 155, 'Север ↑ −Z   |   восток → +X   |   мир 4400 × 3000 stud   |   построены только пять зданий кластера', 18, '#536B78')
    box(70, 190, 1144, 780, '#D8E4CF', '#A9BDA9', 3)
    polygon([(-2200,-1500),(2200,-1500),(2200,-820),(1500,-920),(800,-1080),(0,-1190),(-900,-1140),(-1700,-1050),(-2200,-1100)], 'url(#water)')
    polygon([(-1580,-840),(-1100,-960),(-700,-930),(-250,-550),(-650,-130),(-1250,-210)], '#EDDBC0')
    polygon([(-200,-880),(1100,-780),(1470,-540),(1440,250),(700,260),(0,-100),(-250,-550)], '#D5E3EF')
    polygon([(-1480,250),(-950,80),(-350,200),(250,660),(100,940),(-1300,800)], '#DADAE9')
    polygon([(850,390),(1520,460),(1470,870),(1100,960),(200,950),(400,680)], '#E5D3C2')
    polygon([(-2150,-200),(-1730,-400),(-1670,650),(-1480,1050),(-2100,1100)], '#E9E1B8')
    polygon([(1680,-530),(2180,-610),(2180,100),(1660,200)], '#EBDFC1')
    # Filled, varied block shapes, not a universal rectangular parcel grid.
    for a, b, c, d in [((-1400,-680),(-1200,-730),(-1160,-550),(-1360,-490)),
                       ((-1420,-120),(-1210,-170),(-1170,70),(-1380,100)),
                       ((-1250,510),(-1100,470),(-1080,730),(-1260,760)),
                       ((-450,260),(-220,260),(-80,470),(-440,490)),
                       ((-320,-830),(-60,-850),(-40,-540),(-300,-510)),
                       ((50,-80),(230,-150),(420,30),(280,170)),
                       ((900,-580),(1060,-650),(1130,-450),(960,-390)),
                       ((930,400),(1110,400),(1140,620),(960,620))]:
        polygon([a,b,c,d], '#B7C6B4')
    for p in [(-2050,-880),(-1850,-900),(-1950,1200),(-1350,1230),(-800,1280),(-200,1250),(400,1250),(1050,1270),(1800,1100),(1960,600)]:
        x,y=xy(p)
        for dx,dy in [(-9,4),(8,-4),(18,9)]:
            add(f'<circle cx="{x+dx:.1f}" cy="{y+dy:.1f}" r="9" fill="#91AE8B"/>')
    text(*xy((0,-1330)), 'В О Л Г А', 24, '#397797', 750, 'middle')
    quay=LAYOUT['quay']
    poly(quay, '#ECDEB9', 13); poly(quay, '#538F9D', 2)
    label((-1850,-1030), 'Quay · прогулочная дуга', 14, '#467785')
    for path in [RING,S1,S2,S3,S4,S5,S6,HIGHWAY]:
        poly(path, '#EDE9DA', 23 if path==RING else 15)
    poly(RING,'#405769',16); poly(RING,'#B8C8C6',1.5)
    for path in [S1,S2,S3,S4,S5,S6]:
        poly(path, '#5D7281', 7.8); poly(path, '#E9EFF0', .8, '7 5')
    poly(HIGHWAY, '#516776', 8); poly(FUEL,'#77888E',5)
    poly(DIRT,'#A58C64',7,'8 4')
    oneway=ROAD['O1']
    poly(oneway,'#77888E',3.9); label((-1280,-320),'O1 →',13)
    poly(next(r['points'] for r in LAYOUT['rails'] if r['id']=='R01'),'#8B7C6C',3,'5 4')
    label((-1500,-1120),'R01 · ж/д выше A0',12)
    label((-360,-520),'S1 · диагональный проспект',16)
    label((-1570,870),'A0 · 2+2',16)
    label((-2180,340),'D1 · грунт',14)
    label((1740,-110),'H1',14)
    label((-1290,-820),'ИСТОРИЧЕСКИЙ',16)
    label((100,-790),'ДЕЛОВОЙ',16)
    label((-1350,80),'СПАЛЬНЫЙ',16)
    label((920,600),'ПРОМЗОНА',16)
    label((-2150,-130),'ЧАСТНЫЙ',15)
    label((1770,-510),'ТРАССА / АЗС',14)
    label((-900,1420),'ПОСАДКИ / ХОЛМЫ / ДАЛЬНИЕ СИЛУЭТЫ',14,'#5B7C59')
    # Train spur and depot roads are explicit connections, not projected spawns.
    poly([(500,800),(500,920)],'#AA586C',4)
    poly([(1600,650),(1350,850)],'#77888E',4)
    poly([(900,1000),(1200,1000),(1200,940)],'#77888E',4)
    poly([(1250,450),(1040,700),(880,700)],'#77888E',4)
    # School practice and dealer test circuits reserve parcels off the street.
    for a,b,title in [((180,-200),(480,160),'ПРАКТИКА'),((1240,-500),(1450,-180),'ТЕСТ')]:
        x,y=xy(a);xx,yy=xy(b);box(x,y,xx-x,yy-y,'#E8E7DB','#94A5A6',5);text(x+5,y+17,title,10,'#526B78',700)
    # Old IDs ordered round each route; two/six/three extra IDs give 11 per line.
    definitions=[('Bus',BUS,['Bus_Station','Bus_NewBank','Bus_Taxi','Bus_SouthEast','Bus_Depot','Bus_Industrial','Bus_SouthCenter','Bus_Construction','Bus_Postal'],3,'#2386A0',(-3,-3)),
                 ('Trolley',TROLLEY,['Trolley_Station','Trolley_East','Trolley_Square','Trolley_Civic','Trolley_West'],2,'#B88621',(3,3)),
                 ('Tram',TRAM,['Tram_Civic','Tram_NewBank','Tram_Industrial','Tram_Bus','Tram_Depot','Tram_SouthEast','Tram_SouthWest','Tram_Market'],3,'#AF5574',(0,0))]
    result={}
    for name,path,old,fleet,color,offset in definitions:
        total=length(path)
        # Route-specific semantic slots, with Station at s=0 shared Bus/Trolley bay.
        fractions={'Bus':[0,.045,.14,.32,.42,.51,.61,.71,.82],
                   'Trolley':[0,.25,.42,.59,.81],
                   'Tram':[0,.12,.27,.39,.49,.62,.75,.89]}[name]
        stops=[dict(v) for v in LAYOUT['stops'] if v['line']==name]
        for v in stops:v['old']=v['legacy']
        poly(path,color,2.8,'8 5' if name=='Bus' else '2 5' if name=='Trolley' else '',offset)
        for v in stops:
            v['position']=v.get('position',sample(path,v['distance']))
            x,y=xy(v['position']);x+=offset[0];y+=offset[1]
            add(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="4.8" fill="'+('#FFF' if v['old'] else color)+f'" stroke="{color}" stroke-width="2"><title>'+escape(v['id']+f' ({v["position"][0]:.1f}, {v["position"][1]:.1f})')+'</title></circle>')
        stops.sort(key=lambda v:v['distance'])
        result[name]={'length':round(total),'fleet':fleet,'stops':stops,'maxGap':round(max((stops[(i+1)%11]['distance']-v['distance'])%total for i,v in enumerate(stops))),'headway':round((total/22+11*8)/fleet)}
    # Prototype is a typical A0/S1 module; local origin intentionally independent.
    x,y=xy((-1600,450));box(x-24,y-24,48,48,'none','#DF7953',4)
    label((-1550,580),'Б · тестовый узел',13,'#B65B37')
    for id_,name,p in PLACES:
        mark(p,id_)
    mark(CLUSTER_PLACES[1][2], 'П')
    # Cluster inset: all pedestrian paths are explicit two-segment square paths.
    spawn=(CLUSTER['spawn'][0], CLUSTER['spawn'][2])
    x,y=xy(spawn);add(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{300*SCALE}" fill="none" stroke="#3268B0" stroke-width="1.4" stroke-dasharray="4 4"/>')
    text(x+10,y+62,'см. увеличение ниже',12,'#3268B0',750)
    # Expansion directions reserve public corridors beyond this release.
    for points,title in [([(2040,-300),(2160,-320)],'E →'),([(-2050,650),(-2180,650)],'W ←'),([(200,1000),(200,1400)],'S ↓')]:
        poly(points,'#546F63',3,'5 5');label(points[-1],title,12,'#546F63')
    box(1260,190,470,780,'#FFF','#CDD8D7',14)
    text(1285,227,'РЕШЕНИЯ РЕВЬЮ',22,weight=800)
    rows=['A0 ≈ 3200 × 2000 stud','Мир MVP ≈ 4400 × 3000','Плотность: прежние ≤160 корпусов','Новичок: услуги ≤300 stud пешком','Форма: дуга + диагональ + изгибы','Крайний проезд: цель 2–3 мин','Наружу: W / E / S, ж/д на NW']
    for i,row in enumerate(rows):text(1285,266+i*29,row,17)
    text(1285,500,'ТРАНСПОРТ',20,weight=800)
    for i,(name,data) in enumerate(result.items()):
        text(1285,539+i*45,f'{name}: 11 остановок / {data["fleet"]} машин',18,weight=750)
        text(1285,559+i*45,f'ось {data["length"]} stud · интервал ≈{data["headway"]} с*',14,'#617684')
    text(1285,692,'22 старых ID + 11 новых = 33',18,weight=750)
    text(1285,720,'*Расчёт, не замер. Пробки не учтены.',14,'#617684')
    text(1285,767,'ГЕОМЕТРИЯ / БЮДЖЕТ',20,weight=800)
    for i,row in enumerate(['Полоса 15 / тротуар 10 stud','Асфальт 0 / тротуар +0.8','Разметка: Texture, без Part-плёнок','Terrain не проходит через покрытия','19 500 Instances / 10 000 BasePart','Никакой новой игровой механики']):text(1285,803+i*26,row,16)
    # Large newcomer cluster inset keeps labels readable.
    box(70,1010,660,400,'#FFF','#CDD8D7',14)
    text(95,1047,'КЛАСТЕР НОВИЧКА · ПЕШКОМ',22,weight=800)
    def inset(p):return (130+(p[0]+900)*1.35,1100+(p[1]+740)*1.05)
    x,y=inset((-760,-640));box(x,y,120*1.35,80*1.05,'#EDE9DB','#B6C3AD',0)
    for hole in LAYOUT['plazas'][0]['holes']:
        x,y=inset(hole[0]);box(x,y,(hole[1][0]-hole[0][0])*1.35,(hole[2][1]-hole[1][1])*1.05,'#91AE8B',radius=0)
    for path in LAYOUT['pedestrianPaths']:
        coords=[inset(p) for p in path['points']]
        add('<polyline points="'+' '.join(f'{x:.1f},{y:.1f}' for x,y in coords)+'" fill="none" stroke="#C3C9BC" stroke-width="10"/>')
    for id_,name,p in CLUSTER_PLACES:
        x,y=inset(p);box(x-20,y-13,40,26,'#DBE8F5','#6F94BA',6);text(x,y+5,id_,15,weight=800,anchor='middle')
        text(x,y-22,name,14,weight=700,anchor='middle')
    x,y=inset(spawn);add(f'<circle cx="{x}" cy="{y}" r="8" fill="#E7AB38" stroke="#FFF" stroke-width="2"/>');text(x+15,y+17,'спавн',12,weight=700)
    text(95,1385,'Площадь 120×80 · входы из CityRegistry · остальное покрытие — газон',15,'#617684')
    box(760,1010,970,400,'#FFF','#CDD8D7',14)
    text(785,1047,'ИГРОВЫЕ ТОЧКИ / ПАРКОВКИ У КАЖДОЙ',22,weight=800)
    for i,(id_,name,p) in enumerate(PLACES[4:]):
        col=i//9;row=i%9;text(785+col*465,1083+row*31,f'{id_}  {name}',16,weight=600)
    text(70,1455,'После пяти зданий — СТОП на ревью. Остальные точки 05–22 остаются резервами следующих этапов.',21,'#815321',750)
    add('</g></svg>')
    (ROOT/'docs/images/city-v2-plan.svg').write_text('\n'.join(SVG)+'\n')
    trip=length(DIRT)+length(S1)+hypot(1600-1550,-150+600)+length(HIGHWAY[:2])+length(FUEL)
    dirt=length(DIRT);paved=trip-dirt
    result['trip']={'dirt':round(dirt),'paved':round(paved),'total':round(trip),'seconds':round(dirt/(25/1.008)+paved/(45/1.008)+24)}
    print(json.dumps(result,ensure_ascii=False,indent=2))


if __name__=='__main__':
    draw()
