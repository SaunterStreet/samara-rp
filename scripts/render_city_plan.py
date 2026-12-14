#!/usr/bin/env python3
"""Validate the planning JSON and export matching SVG/PNG maps.

python scripts/render_city_plan.py            # Python + Pillow for PNG
python scripts/render_city_plan.py --check    # standard library only
The script reads docs/city_plan.json and never connects to Studio.
"""
import argparse
import hashlib
import html
import json
import math
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / 'docs/city_plan.json'
SVG = ROOT / 'docs/images/city-master-plan-v2.svg'
PNG = ROOT / 'docs/images/city-master-plan-v2.png'
DOC = ROOT / 'docs/CITY_MASTER_PLAN.md'
START = '<!-- city-plan-tables:start -->'
END = '<!-- city-plan-tables:end -->'


def length(points):
    return sum(math.dist(a, b) for a, b in zip(points, points[1:]))


def overlap(a, b):
    return min(a[2], b[2]) > max(a[0], b[0]) + .01 and min(a[3], b[3]) > max(a[1], b[1]) + .01


def grid_path(points, grid):
    """Expand orthogonal centerlines so gaps and disconnected roads are visible."""
    cells = []
    for a, b in zip(points, points[1:]):
        assert a != b and (a[0] == b[0] or a[1] == b[1]), (a, b)
        assert all(v % grid == 0 for v in (*a, *b)), (a, b)
        count = (abs(b[0] - a[0]) + abs(b[1] - a[1])) // grid
        step = ((b[0] - a[0]) // count, (b[1] - a[1]) // count)
        cells.extend((a[0] + i * step[0], a[1] + i * step[1]) for i in range(count))
    cells.append(tuple(points[-1]))
    return cells


def conflicts(data):
    result = []
    plots = [p for p in data['plots'] if p['kind'] not in {'reserve', 'park'}]
    for index, a in enumerate(plots):
        for b in plots[index + 1:]:
            if overlap(a['rect'], b['rect']):
                result.append(f"plots {a['id']} / {b['id']}")
        for road in data['roads']:
            half = road['reserve'] / 2
            for p, q in zip(road['points'], road['points'][1:]):
                if overlap(a['rect'], [min(p[0], q[0])-half, min(p[1], q[1])-half,
                                       max(p[0], q[0])+half, max(p[1], q[1])+half]):
                    result.append(f"plot {a['id']} / road {road['id']}")
                    break
        for water in data['water']:
            if overlap(a['rect'], water['rect']):
                result.append(f"plot {a['id']} / water {water['id']}")
        rail_corridors = data['rail'] + [r for r in data['transit'] if r['mode'] == 'tram']
        for rail in rail_corridors:
            # The station parcel explicitly includes its northern track/platform strip.
            if a['id'] == 'ST' and rail['id'] == 'RAIL':
                continue
            half = data['major_tile_stud'] / 2
            for p, q in zip(rail['points'], rail['points'][1:]):
                if overlap(a['rect'], [min(p[0], q[0])-half, min(p[1], q[1])-half,
                                       max(p[0], q[0])+half, max(p[1], q[1])+half]):
                    result.append(f"plot {a['id']} / rail {rail['id']}")
                    break
    return result


def validate(data):
    world = data['world']
    grid = data['grid_stud']
    assert len({p['id'] for p in data['plots']}) == len(data['plots']), 'Duplicate plot'
    assert len({m['name'] for m in data['markers']}) == len(data['markers']), 'Duplicate marker'
    for plot in data['plots']:
        x0, z0, x1, z1 = plot['rect']
        assert x0 < x1 and z0 < z1 and all(abs(v / data.get('plot_grid_stud', grid) - round(v / data.get('plot_grid_stud', grid))) < 1e-6 for v in plot['rect']), plot['id']
        assert world[0] <= x0 < x1 <= world[2] and world[1] <= z0 < z1 <= world[3], plot['id']
    graph = {}
    for road in data['roads']:
        cells = grid_path(road['points'], grid)
        for a, b in zip(cells, cells[1:]):
            graph.setdefault(a, set()).add(b)
            graph.setdefault(b, set()).add(a)
        assert all(world[0] <= x <= world[2] and world[1] <= z <= world[3] for x, z in cells), road['id']
    reached = set()
    pending = [next(iter(graph))]
    while pending:
        point = pending.pop()
        if point not in reached:
            reached.add(point)
            pending.extend(graph[point] - reached)
    assert reached == set(graph), f'Disconnected road centerlines: {len(graph) - len(reached)} cells'
    for water in data['water']:
        assert water['bed_y'] < water['surface_y'] < data['axes']['ground_y'], water['id']
        assert all(v % 4 == 0 for v in [water['bed_y'], water['surface_y']]), water['id']
        x0, z0, x1, z1 = water['rect']
        assert world[0] <= x0 < x1 <= world[2] and world[1] <= z0 < z1 <= world[3], water['id']
    for route in data['transit']:
        cells = set(grid_path(route['points'], grid))
        assert all(tuple(s['point']) in cells for s in route['stops']), route['id']
        if route['mode'] != 'tram':
            assert cells <= set(graph), f"{route['id']}: route leaves road centerlines"
        if route['mode'] in {'bus_trolley', 'tram'}:
            assert route['points'][0] == route['points'][-1], route['id']
            stops = route['stops']
            assert 12 <= len(stops) <= 15, route['id']
            distances = [math.dist(a['point'], b['point']) for a, b in zip(stops, stops[1:]+stops[:1])]
            assert all(250 <= d <= 400 for d in distances), (route['id'], distances)
        else:
            assert 4 <= len(route['stops']) <= 5, route['id']
    for walk in data['walks']:
        seconds = length(walk['points']) / data['walk_stud_s'] + walk['crossing_delay_s']
        assert seconds <= walk['max_s'], (walk['id'], seconds)
    for drive in data['drive_checks']:
        seconds = length(drive['points']) / data['speed_stud_s']
        assert drive['min_s'] <= seconds <= drive['max_s'], (drive['id'], seconds)
    for district in data['districts']:
        assert district['phone_triangles'] + data['budget']['actor_triangles_reserve'] <= data['budget']['phone_triangles']
    known_plots = {p['id'] for p in data['plots']}
    for marker in data['markers']:
        assert marker['plot'] in known_plots or marker['plot'] == 'world', marker['name']
        x, _, z = marker['point']
        assert world[0] <= x <= world[2] and world[1] <= z <= world[3], marker['name']
    if data.get('version', 1) >= 2:
        validate_first_block(data)
    problems = conflicts(data)
    assert not problems, '\n'.join(problems)


class Canvas:
    """One set of drawing primitives for the SVG and the PNG."""
    def __init__(self, width, height, raster):
        self.width, self.height = width, height
        self.elements = []
        self.fonts = {}
        self.image = None
        if raster:
            from PIL import Image, ImageDraw
            self.image = Image.new('RGB', (width, height), '#f6f2e9')
            self.draw = ImageDraw.Draw(self.image)

    def rect(self, box, fill, stroke=None, width=1):
        x0,y0,x1,y1 = box
        self.elements.append(f'<rect x="{x0:.2f}" y="{y0:.2f}" width="{x1-x0:.2f}" height="{y1-y0:.2f}" fill="{fill}" stroke="{stroke or "none"}" stroke-width="{width}"/>')
        if self.image:
            self.draw.rectangle(box, fill=fill, outline=stroke, width=max(1, round(width)))

    def line(self, points, color, width=1, dash=False):
        coords=' '.join(f'{x:.2f},{y:.2f}' for x,y in points)
        self.elements.append(f'<polyline points="{coords}" fill="none" stroke="{color}" stroke-width="{width:.2f}" stroke-linejoin="round" stroke-linecap="round"'+(' stroke-dasharray="8 7"' if dash else '')+'/>')
        if self.image:
            if dash:
                for a,b in zip(points,points[1:]):
                    d=math.dist(a,b)
                    for start in range(0,math.ceil(d),15):
                        end=min(start+8,d)
                        self.draw.line([(a[0]+(b[0]-a[0])*start/d,a[1]+(b[1]-a[1])*start/d),
                                        (a[0]+(b[0]-a[0])*end/d,a[1]+(b[1]-a[1])*end/d)],fill=color,width=max(1,round(width)))
            else:
                self.draw.line(points, fill=color, width=max(1,round(width)), joint='curve')

    def circle(self, point, radius, fill, stroke=None, width=1):
        x,y=point
        self.elements.append(f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{radius:.2f}" fill="{fill}" stroke="{stroke or "none"}" stroke-width="{width}"/>')
        if self.image:
            self.draw.ellipse([x-radius,y-radius,x+radius,y+radius],fill=fill,outline=stroke,width=round(width))

    def text(self, point, value, size=18, color='#243b39', bold=False, center=False):
        x,y=point
        weight='700' if bold else '400'
        self.elements.append(f'<text x="{x:.2f}" y="{y+size*.78:.2f}" font-family="DejaVu Sans, Arial, sans-serif" font-size="{size}" font-weight="{weight}" text-anchor="{"middle" if center else "start"}" fill="{color}">{html.escape(str(value))}</text>')
        if self.image:
            from PIL import ImageFont
            key=(size,bold)
            if key not in self.fonts:
                filenames=[('/System/Library/Fonts/Supplemental/Arial Bold.ttf' if bold else '/System/Library/Fonts/Supplemental/Arial.ttf'),
                           ('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf' if bold else '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'),
                           ('C:/Windows/Fonts/arialbd.ttf' if bold else 'C:/Windows/Fonts/arial.ttf')]
                font=next((p for p in filenames if Path(p).is_file()),None)
                if font is None:
                    raise RuntimeError('A Cyrillic Arial or DejaVu Sans font is required')
                self.fonts[key]=ImageFont.truetype(font,size)
            font=self.fonts[key]
            left=x-font.getlength(str(value))/2 if center else x
            self.draw.text((left,y),str(value),font=font,fill=color,anchor='lt')

    def svg(self):
        return ('<svg xmlns="http://www.w3.org/2000/svg" width="'+str(self.width)+'" height="'+str(self.height)+'" viewBox="0 0 '+str(self.width)+' '+str(self.height)+'">\n'+ '\n'.join(self.elements)+'\n</svg>\n')


def render(data, raster):
    settings=data['render'];canvas=Canvas(settings['width'],settings['height'],raster)
    x0,z0,x1,z1=data['world'];scale=settings['map_width']/(x1-x0)
    left,top=settings['map_x'],settings['map_y'];bottom=top+(z1-z0)*scale;right=left+settings['map_width']
    def point(p):return left+(p[0]-x0)*scale,top+(p[1]-z0)*scale
    def box(r):return (*point(r[:2]),*point(r[2:]))
    canvas.rect((0,0,canvas.width,canvas.height),'#f6f2e9')
    canvas.text((left,44),'САМАРА  /  ГОРОД, КОТОРЫЙ МОЖНО ПОСТРОИТЬ',44,bold=True)
    canvas.text((left,112),f"Генплан ручной стройки · {data['date']} · проектные координаты X / Z",24)
    core=data['core']
    dimensions=f"Мир {x1-x0:,} × {z1-z0:,} stud   ·   ядро {core[2]-core[0]:,} × {core[3]-core[1]:,}   ·   один шаг {data['grid_stud']} stud"
    canvas.text((left,164),dimensions.replace(',', ' '),25,color='#687c72')
    canvas.rect((left,top,right,bottom),'#e5ebdb',stroke='#8d9a8c',width=2)
    for d in data['districts']:canvas.rect(box(d['rect']),d['color'])
    for plot in data['plots']:
        if plot['kind']=='park':canvas.rect(box(plot['rect']),'#bed4ae',stroke='#7f9e71',width=1)
    for plot in data['plots']:
        if plot['kind']=='reserve':
            b=box(plot['rect']);canvas.rect(b,'#dde3d0',stroke='#a5b197',width=2)
            canvas.text(((b[0]+b[2])/2,(b[1]+b[3])/2-12),plot['id']+' · РЕЗЕРВ',18,center=True,bold=True)
    # Minor grid is deliberately quiet; the 76-stud grid carries the road tile alignment.
    for step,color,width in [(data['grid_stud'],'#d9dfd1',.35),(data['major_tile_stud'],'#c4cdbf',.65)]:
        for x in range(x0,x1+1,step):canvas.line([point((x,z0)),point((x,z1))],color,width)
        for z in range(z0,z1+1,step):canvas.line([point((x0,z)),point((x1,z))],color,width)
    for water in data['water']:
        b=box(water['rect']);canvas.rect(b,'#86b9ca',stroke='#5795ad',width=2)
        for z in range(int(b[1])+22,int(b[3]),34):canvas.line([(b[0]+8,z),(b[2]-8,z)],'#a6ccd8',1)
        canvas.text(((b[0]+b[2])/2,(b[1]+b[3])/2-12),'ПРУД' if water['kind']=='pond' else water['title'].upper(),20 if water['kind']=='pond' else 32,color='#28617a',bold=True,center=True)
    for road in sorted(data['roads'], key=lambda r: r['width']):
        pts=[point(p) for p in road['points']]
        canvas.line(pts,'#f6f2e9',(road['reserve']+10)*scale)
        canvas.line(pts,'#747d7b',road['width']*scale)
        if road['kind']=='R4':canvas.line(pts,'#f3d8a2',1.2,dash=True)
    for rail in data['rail']:
        color='#8b4d7d' if rail['id'].startswith('TR_') else '#434c51'
        canvas.line([point(p) for p in rail['points']],color,3,dash=True)
    for route in data['transit']:
        color='#8b4d7d' if route['mode']=='tram' else '#ba6b3b' if route['mode']=='minibus' else '#527a5a'
        if route['mode']!='bus_trolley':canvas.line([point(p) for p in route['points']],color,3,dash=True)
        for stop in route['stops']:canvas.circle(point(stop['point']),3.2,color,stroke='#fff8ee')
    for crossing in data['crossings']:
        x,y=point(crossing['point']);canvas.line([(x-7,y-7),(x+7,y+7)],'#222f31',2);canvas.line([(x-7,y+7),(x+7,y-7)],'#222f31',2)
    for plot in data['plots']:
        if plot['kind']=='reserve':continue
        b=box(plot['rect'])
        if plot['kind']!='park':canvas.rect(b,'#f5eddb' if plot['phase']<=2 else '#e4e1d6',stroke='#958c7b',width=1.1)
        canvas.text(((b[0]+b[2])/2,(b[1]+b[3])/2-8),plot['id'],16,bold=True,center=True)
    for d in data['districts']:
        r=d['rect'];p=point(((r[0]+r[2])/2,r[1]));canvas.text((p[0],p[1]-26),d['title'].upper(),19,bold=True,center=True)
    # Core boundary and coordinate ticks make it possible to transfer the drawing to Studio.
    b=box(data['core']);canvas.line([(b[0],b[1]),(b[2],b[1]),(b[2],b[3]),(b[0],b[3]),(b[0],b[1])],'#3c635b',2,dash=True)
    tick=data['major_tile_stud']*20
    for x in range(x0,x1+1,tick):canvas.text((point((x,z0))[0],top-28),str(x),17,center=True)
    for z in range(z0,z1+1,tick):canvas.text((left-70,point((x0,z))[1]-9),str(z),16)
    x,y=right-80,top+42
    canvas.line([(x,y+65),(x,y)],'#244a43',5);canvas.line([(x-12,y+18),(x,y),(x+12,y+18)],'#244a43',4);canvas.text((x,y-28),'С',23,bold=True,center=True)
    # Focus inset for the first build; the global drawing remains to scale.
    panel=settings['panel_x'];y=270
    canvas.text((panel,y),'ПЕРВЫЙ ИГРАБЕЛЬНЫЙ БЛОК',25,bold=True);y+=42
    ib=(panel,y,panel+700,y+540);canvas.rect(ib,'#e9e3d5',stroke='#9eac9a',width=2)
    first_plots=[p for p in data['plots'] if p['id'] in {'ST','BN','PH','CU','FW','DO'}]
    first_roads=[r for r in data['roads'] if r['id']=='S0']
    extent=[p['rect'][:2] for p in first_plots]+[p['rect'][2:] for p in first_plots]
    extent += [p for r in first_roads for p in r['points']]
    margin=data['grid_stud']*2
    area=[min(p[0] for p in extent)-margin,min(p[1] for p in extent)-margin,
          max(p[0] for p in extent)+margin,max(p[1] for p in extent)+margin]
    factor=min(680/(area[2]-area[0]),510/(area[3]-area[1]))
    inset_left=panel+(700-(area[2]-area[0])*factor)/2
    def ip(p):return inset_left+(p[0]-area[0])*factor,y+15+(p[1]-area[1])*factor
    for road in first_roads:canvas.line([ip(p) for p in road['points']],'#7d8681',18)
    for plot in first_plots:
        a,b=ip(plot['rect'][:2]),ip(plot['rect'][2:]);canvas.rect((*a,*b),'#f8efdc',stroke='#8e927e',width=2)
        label={'ST':'ВОКЗАЛ / ПАСПОРТ','BN':'БАНК','PH':'СВЯЗЬ','CU':'КУРЬЕР','FW':'ЦЕХ','DO':'ОБЩ.'}[plot['id']]
        canvas.text(((a[0]+b[0])/2,(a[1]+b[1])/2-10),label,17,bold=True,center=True)
    for a in data.get('first_block',{}).get('placements',[]):
        b=a['bounds_world_xz'];p0,p1=ip(b[:2]),ip(b[2:]);canvas.rect((*p0,*p1),'#acbdb3',stroke='#34574b',width=1.4)
    for walk in data['walks']:canvas.line([ip(p) for p in walk['points']],'#d17442',2,dash=True)
    spawn=ip(data['walks'][0]['points'][0]);canvas.circle(spawn,9,'#d2743e',stroke='#fff8ed',width=2);canvas.text((spawn[0]-44,spawn[1]-32),'СПАВН',18,bold=True)
    y+=565
    for walk in data['walks']:
        sec=length(walk['points'])/data['walk_stud_s']+walk['crossing_delay_s']
        canvas.text((panel,y),f"{walk['title']}  ·  {sec:.0f} с пешком",21);y+=31
    y+=28;canvas.text((panel,y),'КАК ЧИТАТЬ КАРТУ',25,bold=True);y+=48
    legend=[('#747d7b','R4 76 stud / R2 38 stud'),('#8b4d7d','Трамвай и отдельные платформы'),('#527a5a','Общие остановки автобус / троллейбус'),('#ba6b3b','Маршрутка №101'),('#434c51','Резерв электрички'),('#86b9ca','Terrain Water, поверхность y = −4'),('#e4e1d6','Участок с кодом → таблица в плане'),('#dde3d0','Резерв на будущие обновления')]
    for color,label in legend:
        canvas.rect((panel,y+3,panel+26,y+23),color);canvas.text((panel+40,y),label,20);y+=38
    y+=20;canvas.text((panel,y),'ОПОРНЫЕ МЕСТА',25,bold=True);y+=43
    key=['ST','BN','CU','FW','SQ','SO','DS','DL','HO','DB','DT','IM','PK','DA','VE','KD','FE','SB']
    by_id={p['id']:p for p in data['plots']}
    for id in key:
        canvas.text((panel,y),f'{id}   {by_id[id]["title"]}',20);y+=30
    y+=23
    for line in ['Все размеры и бюджеты — проектные.','Вокзал / первая рамка дорог сохранены.','Проверка Play и FPS — НЕ ПРОВЕРЕНО.']:
        canvas.text((panel,y),line,19,color='#795849');y+=29
    # Scale and the build sequence stay outside the geographic drawing.
    y=bottom+70
    canvas.text((left,y),'МАСШТАБ',21,bold=True);y+=36
    unit=data['major_tile_stud']*10
    for index,(stud,color) in enumerate([(0,'#223f39'),(unit,'#e8e0ca'),(2*unit,'#223f39')]):
        if index<2:canvas.rect((left+index*unit*scale,y,left+(index+1)*unit*scale,y+18),color,stroke='#223f39')
        canvas.text((left+stud*scale,y+30),f'{stud} stud',17,center=index>0)
    center_drive=next(d for d in data['drive_checks'] if d['id']=='center')
    drive_length=length(center_drive['points'])
    scale_label=f'{2*unit:,} stud = {2*unit/data["speed_stud_s"]:.1f} с на 100 км/ч   ·   проспект {drive_length:,.0f} stud = {drive_length/data["speed_stud_s"]:.1f} с'
    canvas.text((left+500,y),scale_label.replace(',', ' '),23)
    y+=91
    canvas.text((left,y),'СТРОИТЬ ПО ЧАСТЯМ',23,bold=True);y+=42
    phases=['1  Вокзал + первые работы','2  Центр + автошкола','3  Жильё + роли','4  Депо + частный сектор','5  Трасса + посёлок','6  Волга + электричка']
    for i,label in enumerate(phases):canvas.text((left+(i%3)*780,y+(i//3)*39),label,22)
    return canvas


def tables(data):
    lines=['## Участки и палитра','','Размер участка включает двор и подъезд. Имена шаблонов взяты из каталога исходников и `assets/asset-ids.json`. Их наличие под тем же именем в текущей Studio Palette — НЕ ПРОВЕРЕНО.','','| Код | Участок | X / Z, центр | Размер, stud | Этап | Модели / назначение |','| --- | --- | --- | --- | ---: | --- |']
    for p in data['plots']:
        x,z,X,Z=p['rect'];models=', '.join('`'+m+'`' for m in p['models']) or p.get('note','Собственная геометрия')
        lines.append(f"| {p['id']} | {p['title']} | {(x+X)/2:g} / {(z+Z)/2:g} | {X-x} × {Z-z} | {p['phase']} | {models} |")
    lines+=['','## Дорожные и рельсовые коридоры','','Координаты последовательных точек оси X / Z в stud. Замкнутые петли возвращаются в первую точку. Это резервы плана; окончательные радиусы и уровни пересечений требуют разметки до стройки.','','| ID | Назначение | Профиль / резерв | Точки X / Z | Этап |','| --- | --- | --- | --- | ---: |']
    for r in data['roads'] + data['rail']:
        profile=f"{r['kind']} / {r['reserve']} stud" if 'kind' in r else f"Рельсы / {data['major_tile_stud']} stud"
        coords=' → '.join(f"{x} / {z}" for x,z in r['points'])
        lines.append(f"| {r['id']} | {r['title']} | {profile} | {coords} | {r['phase']} |")
    lines+=['','## Линии и остановки','','Б и Т используют один набор физических остановок U. Трамвай имеет отдельные платформы. Кольца показаны осевыми схемами, радиусы поворотов и контактная сеть размечаются при строительстве.','','| Коридор | Линии | Остановок | Длина круга, stud | Без остановок на 100 км/ч | Этап |','| --- | --- | ---: | ---: | ---: | ---: |']
    for t in data['transit']:
        distance=length(t['points']);lines.append(f"| {t['id']} · {t['title']} | {', '.join(t['lines'])} | {len(t['stops'])} | {distance:g} | {distance/data['speed_stud_s']:.1f} с | {t['phase']} |")
    lines+=['','## Игровые точки и будущие TODO-метки','','Координаты ниже проектные. `existing` означает, что CityRegistry уже понимает имя, а не что точка подключена к новому городу. `future` требует отдельной реализации / регистрации. Все Y = 0 — уровень поверхности, при установке сам Part поднимается над полом.','','| Метка | Назначение | Участок | X / Y / Z | Поддержка имени |','| --- | --- | --- | --- | --- |']
    for m in data['markers']:
        lines.append(f"| `{m['name']}` | {m['title']} | {m['plot']} | {' / '.join(str(v) for v in m['point'])} | {m['status']} |")
    lines+=['','## Метки остановок','','BusStop и TramStop ниже — план будущей регистрации маршрута. Сам Part маршрут не создаёт. Общие метки повторно не перечисляются. Для №101 существующие Fuel/Exit/KrasnyYar/Turnaround поддерживаются; Station пока использует общую вокзальную платформу.','','| Метка | Остановка | X / Z |','| --- | --- | --- |']
    seen=set()
    for t in data['transit']:
        for stop in t['stops']:
            if stop['marker'] in seen:continue
            seen.add(stop['marker']);lines.append(f"| `{stop['marker']}` | {stop['title']} | {stop['point'][0]} / {stop['point'][1]} |")
    for stop in data['water_stops']:
        lines.append(f"| `{stop['marker']}` | {stop['title']} · future | {stop['point'][0]} / {stop['point'][1]} |")
    return '\n'.join(lines)+'\n'


def png_source(path):
    raw=path.read_bytes();assert raw[:8]==b'\x89PNG\r\n\x1a\n'
    offset=8
    while offset+12<=len(raw):
        size=struct.unpack('>I',raw[offset:offset+4])[0];kind=raw[offset+4:offset+8];payload=raw[offset+8:offset+8+size]
        if kind==b'tEXt' and payload.startswith(b'city_plan_svg_sha256\x00'):
            return payload.split(b'\x00',1)[1].decode()
        offset+=12+size
    return None


def validate_first_block(data):
    assert data['world']==[-6080,-4560,6080,4560], 'World bounds changed'
    locks=data['built_locks'];fb=data['first_block'];placements=fb['placements']
    station=next(a for a in placements if a['plot']=='ST')
    assert station['bounds_world_xz']==[-1030,-342,-490,-152] and station['position']==[-760,0,-247] and station['yaw_deg']==180
    roads={r['id']:r for r in data['roads']}
    assert roads['S0']['points']==[[-1292,152],[-190,152]] and roads['S0']['reserve']==38
    assert roads['LU1']['points']==[[-1520,-456],[-304,-456],[-304,456],[-1520,456],[-1520,-456]]
    assert locks['Privokzalnaya']['physical_x_edges']==[-1311,-171]
    for i,a in enumerate(placements):
        f=ROOT/'assets/sources'/a['category']/a['palette']
        assert hashlib.sha256((f/(a['palette']+'.fbx')).read_bytes()).hexdigest()==a['fbx_sha256'], f"Stale source measurement: {a['palette']}"
        for b in placements[i+1:]:assert not overlap(a['bounds_world_xz'],b['bounds_world_xz']), (a['palette'],b['palette'])
        if a['plot']!='ST':assert 0<=a['bounds_world_xz'][1]-171<=4, a['palette']
        for road in [roads['S0'],roads['LU1']]:
            for p,q in zip(road['points'],road['points'][1:]):
                r=road['width']/2
                assert not overlap(a['bounds_world_xz'],[min(p[0],q[0])-r,min(p[1],q[1])-r,max(p[0],q[0])+r,max(p[1],q[1])+r]), (a['palette'],road['id'])
    for parcel in data['plots']:
        program=parcel.get('program',{})
        if 'columns'in program:
            w,d=program['largest_footprint_stud'];cols,rows=program['columns'],program['rows'];rect=parcel['rect']
            assert cols*w+(cols-1)*12<=rect[2]-rect[0]+.01 and rows*d+(rows-1)*24<=rect[3]-rect[1]+.01, f"Model group cannot fit {parcel['id']}"
    by_plot={p['id']:p for p in data['plots']}
    for marker in data['markers']:
        if 'layout_status'in marker:
            b=by_plot[marker['plot']]['rect'];x,_,z=marker['point'];assert b[0]<=x<=b[2] and b[1]<=z<=b[3],marker['name']
    assert len({d['id']for d in fb['decor']})==len(fb['decor'])
    assert sum(a['triangles']for a in placements)+data['budget']['actor_triangles_reserve']<=data['budget']['phone_triangles']
    v1=json.loads((ROOT/'assets/plans/city-plan-v1.json').read_text())
    assert data['world']==v1['world'] and data['water']==v1['water'] and data['rail']==v1['rail'], 'World/water/phase-6 rail changed'
    assert [p for p in data['plots']if p['kind']=='reserve']==[p for p in v1['plots']if p['kind']=='reserve'], 'X reserves changed'
    assert next(r for r in data['roads']if r['id']=='BR')==next(r for r in v1['roads']if r['id']=='BR'), 'Bridge changed'


def render_first_block(data,raster):
    c=Canvas(2100,1450,raster);fb=data['first_block'];c.rect((0,0,2100,1450),'#f6f2e9')
    c.text((65,35),'ПРИВОКЗАЛЬНЫЙ БЛОК  /  РЕАЛЬНЫЕ ФУТПРИНТЫ',36,bold=True)
    c.text((65,90),'v2 · 11.11.2026 · координаты X / Z · север сверху · Studio НЕ ПРОВЕРЕНО',22)
    area=[-1560,-500,-150,500];scale=1.02;left,top=85,195
    def point(p):return left+(p[0]-area[0])*scale,top+(p[1]-area[1])*scale
    def box(b):return (*point(b[:2]),*point(b[2:]))
    c.rect(box(area),'#e5ebdb',stroke='#8c9c88',width=2)
    for x in range(-1520,-149,76):c.line([point((x,-500)),point((x,500))],'#d3ddcc',.7)
    for z in range(-456,501,76):c.line([point((-1560,z)),point((-150,z))],'#d3ddcc',.7)
    for r in data['roads']:
        if r['id']not in{'LU1','S0'}:continue
        pts=[point(p)for p in r['points']]
        if r['id']=='S0':
            # End coordinates are tile centres: draw the real square end edges.
            c.rect(box([-1311,133,-171,171]),'#d6cdbb')
            c.rect(box([-1311,140,-171,164]),'#77827e')
        else:
            c.line(pts,'#d6cdbb',38*scale);c.line(pts,'#77827e',24*scale)
        c.line(pts,'#ecdfaa',1.2,dash=True)
    c.rect(box([-1048,-150,-472,131]),'#e8e1cd',stroke='#b6ad92')
    c.rect(box(fb['track_strip']['rect']),'#c6b6a3',stroke='#887d6c');c.line([point((-1030,-361)),point((-490,-361))],'#78624b',2,dash=True)
    for a in fb['placements']:
        b=a['bounds_world_xz'];c.rect(box(b),'#a9c0b2'if a['plot']=='ST'else'#c5b69a',stroke='#3c5c50',width=2)
        ctr=point(((b[0]+b[2])/2,(b[1]+b[3])/2));c.text((ctr[0],ctr[1]-10),a['plot'],21,bold=True,center=True)
        c.circle(point((a['entry_world'][0],a['entry_world'][2])),4.5,'#be6b3e')
    for a in fb['parking']:
        x,_,z=a['position'];w,d=a['size_stud'];c.rect(box([x-w/2,z-d/2,x+w/2,z+d/2]),'#e6deca',stroke='#7d8a7f')
    for a in fb['decor']:
        x,_,z=a['position'];p=point((x,z));name=a['palette']
        if 'Tree'in name or 'Bush'in name:c.circle(p,8 if'Tree'in name else 5,'#86ab72',stroke='#5f8256')
        elif 'lamp'in name:c.circle(p,2.8,'#48545d')
        elif 'bench'in name:c.rect((p[0]-7,p[1]-2,p[0]+7,p[1]+2),'#8b6b4c')
        elif 'bus_stop'in name:c.rect((p[0]-13,p[1]-4,p[0]+13,p[1]+4),'#7da8bc')
        else:c.circle(p,2.2,'#77584b')
    for walk in data['walks']:c.line([point(p)for p in walk['points']],'#c7703c',1.8,dash=True)
    p=point((-760,0));c.circle(p,6,'#b95e31',stroke='#fff');c.text((p[0]+13,p[1]-10),'СПАВН',18,bold=True)
    for z in range(135,171,5):c.rect(box([-840,z,-832,z+2]),'#f7efd9')
    c.text((point((-1050,100))[0],point((-1050,100))[1]),'ПЕШЕХОДНАЯ ПЛОЩАДЬ',18,color='#6b775e')
    c.text((point((-1050,340))[0],point((-1050,340))[1]),'ОБЩИЙ ДВОР / ПАРКОВКА',18,color='#6b775e')
    panel=1580;y=195
    c.text((panel,y),'ЧТО СОХРАНЕНО',24,bold=True);y+=45
    for line in ['ST: 540 × 190 stud','Башня: 360 stud','Рамка R2: 1216 × 912','Ось улицы Z = 152','Центры X: −1292…−190','Внешние края: −1311…−171','Асфальт 24 + 7 + 7 = 38']:
        c.text((panel,y),line,22);y+=33
    y+=35;c.text((panel,y),'АКТИВНАЯ ЛИНИЯ',24,bold=True);y+=43
    for label in ['ST  Вокзал / паспорт','PH  Связист','BN  Сбор','CU  Дудо Пицца','FW  Учебный цех','DO  Общежитие']:
        c.text((panel,y),label,22);y+=35
    y+=22
    for line in ['Фасад/портик: 2 stud','от внешнего края тротуара.','Двор за зданиями.','Точки — реальные входы;','линии — расчётные пути.','37 объектов декора +','6 парковочных мест.','Пути ещё не построены:','полоса 38 stud — резерв.']:
        c.text((panel,y),line,20);y+=30
    for x in [-1520,-1292,-1030,-760,-490,-304]:c.text((point((x,-500))[0],154),str(x),17,center=True)
    for z in [-456,-342,-152,0,152,456]:c.text((15,point((-1560,z))[1]-8),str(z),17)
    c.text((85,1255),'Модели показаны прямоугольниками фактических габаритов, а не контурами стен.',21)
    c.text((85,1295),'Коллизии, проход R15 и имена моделей в Palette должен проверить Claude. Сам файл города не открывался.',21)
    return c


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--check',action='store_true');parser.add_argument('--diagnose',action='store_true');args=parser.parse_args()
    data=json.loads(DATA.read_text())
    if args.diagnose:
        print('\n'.join(conflicts(data)));return
    validate(data)
    canvas=render(data,not args.check);svg=canvas.svg();digest=hashlib.sha256(svg.encode()).hexdigest()
    focus=render_first_block(data,not args.check);focus_svg=focus.svg();focus_digest=hashlib.sha256(focus_svg.encode()).hexdigest()
    focus_path=ROOT/'docs/images/first-block-v2'
    existing_doc=DOC.read_text();assert START in existing_doc and END in existing_doc
    generated=tables(data)
    expected_doc=existing_doc.split(START)[0]+START+'\n'+generated+END+existing_doc.split(END)[1]
    if args.check:
        assert SVG.read_text()==svg,'Stale city-master-plan.svg, run renderer'
        assert png_source(PNG)==digest,'Stale city-master-plan.png, run renderer'
        assert existing_doc==expected_doc,'Stale generated coordinate tables'
        assert focus_path.with_suffix('.svg').read_text()==focus_svg,'Stale first-block SVG'
        assert png_source(focus_path.with_suffix('.png'))==focus_digest,'Stale first-block PNG'
        print(f"PASS city plan: {len(data['plots'])} plots, {len(data['markers'])} point markers, {len(data['transit'])} routes, connected road network, no plot/road/water/rail overlaps (station track strip reserved)")
        return
    from PIL.PngImagePlugin import PngInfo
    SVG.parent.mkdir(parents=True,exist_ok=True);SVG.write_text(svg)
    meta=PngInfo();meta.add_text('city_plan_svg_sha256',digest)
    canvas.image.save(PNG,pnginfo=meta,optimize=True)
    focus_path.with_suffix('.svg').write_text(focus_svg)
    focus_meta=PngInfo();focus_meta.add_text('city_plan_svg_sha256',focus_digest)
    focus.image.save(focus_path.with_suffix('.png'),pnginfo=focus_meta,optimize=True)
    # Old documentation links remain valid and show the same current map.
    (ROOT/'docs/images/city-master-plan.svg').write_text(svg)
    canvas.image.save(ROOT/'docs/images/city-master-plan.png',pnginfo=meta,optimize=True)
    DOC.write_text(expected_doc)
    print(f'WROTE {SVG.relative_to(ROOT)} and {PNG.relative_to(ROOT)}')


if __name__=='__main__':
    main()
