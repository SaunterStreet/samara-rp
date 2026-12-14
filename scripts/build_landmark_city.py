# -*- coding: utf-8 -*-
"""Authored compact Samara layout, independent of the historical OSM road database.

Positions are art direction, not random or surveyed. All residence groups have explicit
courtyard membership and entrance paths. Regenerate data after changes, never hand-edit Luau.
"""
import json, math
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
buildings=[];courts=[]
size={'CourtyardHistoric':(62,28,39.4),'CourtyardCorner':(64,29,58),'CourtyardModern':(64,29,52.25),
      'SamaraRailStation':(208.14,132.5,188.2),'SoyuzMuseum':(86,64,135),'KuibyshevOpera':(194,82,55),
      'VolgaMall':(136,76,51.35),'NeighborhoodMall':(96,48,33),'CarShowroom':(64,36,18),
      'FactoryHall':(80,62,27),'DrivingSchool':(45,28,18),'GarageRow':(52,22,12),'Kiosk':(14,10,10),'PizzaShopHouse':(62,28,39.4),'MarketShopHouse':(62,28,39.4)}

def building(id,asset,x,z,yaw=0,**kw):
    w,d,h=size[asset];scale=kw.get('Scale',[1,1,1]);w*=scale[0];h*=scale[1];d*=scale[2];b=dict(Id=id,Asset=asset,X=x,Z=z,W=w,D=d,H=h,Yaw=yaw,**kw);buildings.append(b);return b

def point(b,x,z):
    a=math.radians(b['Yaw']);return [round(b['X']+x*math.cos(a)+z*math.sin(a),3),round(b['Z']-x*math.sin(a)+z*math.cos(a),3)]

def court(id,x,z,w,d,members,kind='Garden',entry='West'):
    paths=[]
    for b in members:
        b['CourtyardId']=id;b['Residential']=True
        # Both elevations have entries; choose the elevation facing the court.
        a=point(b,0,-b['D']/2-2);back=point(b,0,b['D']/2+2)
        face=-1 if math.dist(a,[x,z])<math.dist(back,[x,z]) else 1
        for local_x in(-b['W']*.19,b['W']*.19):
            origin=point(b,local_x,face*(b['D']/2+2))
            to=[max(x-w/2+3,min(x+w/2-3,origin[0])),max(z-d/2+3,min(z+d/2-3,origin[1]))]
            paths.append(dict(From=origin,To=to,Building=b['Id']))
    c=dict(Name=id,X=x,Z=z,W=w,D=d,Kind=kind,Entry=entry,Members=[b['Id']for b in members],Paths=paths)
    courts.append(c);return c

def rows(id,x,z,dx=36,dz=58,kind='Modern'):
    members=[]
    for row in(-1,1):
        for col in(-1,1):
            asset='Courtyard'+(kind if row<0 else 'Corner' if kind=='Modern' else kind)
            members.append(building(id+str(row)+str(col),asset,x+col*dx,z+row*dz,180 if row<0 else 0))
    court(id,x,z,dx*2+62,dz*2-40,members,'Play','West')
    return members

station=building('RailStation','SamaraRailStation',0,425,Collision='Station')
rocket=building('Soyuz','SoyuzMuseum',305,-245,180,Collision='Rocket')
theatre=building('Opera','KuibyshevOpera',-270,-255,180,Collision='Theatre',Scale=[.85,.85,.85])
building('VolgaRetail','VolgaMall',355,145,Brand='Mall',SignY=38)
building('LocalRetail','NeighborhoodMall',-410,190,Brand='LocalMall',SignY=20)
building('Showroom','CarShowroom',195,130,Brand='Auto')
building('Workshop','FactoryHall',-445,350,Open=True,Brand='Factory')
building('DrivingSchool','DrivingSchool',435,410,Brand='School')
building('FactoryGarages','GarageRow',-445,432)
# Quarter fronts and rear entries are both authored in the residential modules.
rows('FactoryHomes',-290,375,kind='Historic')
building('FactoryCourtGarages','GarageRow',-376,375,-90,CourtyardId='FactoryHomes')
rail=rows('RailHomes',275,382,dx=34,dz=62)
historic=rows('HistoricCourt',-270,85,kind='Historic')
building('HistoricGarages','GarageRow',-363,85,-90,CourtyardId='HistoricCourt')
cosmic=rows('CosmicCourt',300,-121,dz=45)
central=rows('BoulevardCourt',150,-155)
river=[building('RiverNorth'+str(i),'CourtyardHistoric',x,-275,180)for i,x in enumerate((114,186))]
court('RiverGarden',150,-244,130,26,river,'Garden','West')
west=[building('WestNorth','CourtyardHistoric',-420,-258,180),building('WestSouth','CourtyardCorner',-420,-92),building('WestEast','CourtyardHistoric',-375,-170,90)]
court('TheatreNeighbors',-432,-175,70,108,west,'Play','West')
east=[building('EastNorth','CourtyardModern',445,-241,180),building('EastSouth','CourtyardCorner',445,-90),building('EastWest','CourtyardModern',398,-180,-90)]
court('CosmicNeighbors',447,-168,58,100,east,'Play','East')
westcentral=[building('WestCentralN','CourtyardHistoric',-420,20,180),building('WestCentralS','CourtyardHistoric',-420,85)]
court('MarketCourt',-420,52,70,28,westcentral,'Garden','West')
stationhomes=[building('PizzaHouse','PizzaShopHouse',-150,350,Shops=[dict(Brand='Pizza',X=0,Width=48,Pickup=True)]),building('StationHouse','CourtyardHistoric',-150,440)]
court('ArrivalCourt',-150,395,62,48,stationhomes,'Garden','West')
retailhomes=[building('RetailHome'+str(i),'CourtyardModern' if i%2==0 else 'CourtyardCorner',x,225)for i,x in enumerate((170,245,320,395))]
for b in retailhomes:court('RetailGarden'+b['Id'],b['X'],200,62,16,[b],'Pocket','North')
# Continuous pedestrian street frontage, with short rear courts rather than orphan houses.
for row,z in enumerate((-270,-190,-110,45,125,205)):
    for side,x in ((-1,-123),(1,-38)):
        b=building('Leningrad'+str(side)+'_'+str(row),'CourtyardHistoric' if row%3!=1 else 'CourtyardCorner',x,z,-90 if side<0 else 90)
        court('LeningradCourt'+str(side)+'_'+str(row),-159 if side<0 else -6,z,28 if side<0 else 24,45,[b],'Pocket','North')
        if row==3 and side==-1:
            b['Asset']='MarketShopHouse';b['Shops']=[dict(Brand='Market',X=0,Width=42)]
        if row==4 and side==1:b['Shops']=[dict(Brand='Bank',X=0,Width=42)]
        if row==2 and side==-1:b['Shops']=[dict(Brand='Pharmacy',X=0,Width=40)]
# Retail tenants share the malls; no separate oversized buildings for small shops.
next(b for b in buildings if b['Id']=='VolgaRetail')['Shops']=[dict(Brand='Magnolia',X=-37,Width=54),dict(Brand='Burger',X=9,Width=28),dict(Brand='Electronics',X=48,Width=32)]
next(b for b in buildings if b['Id']=='LocalRetail')['Shops']=[dict(Brand='Market',X=-24,Width=40),dict(Brand='Bakery',X=24,Width=40)]
# Goal6: replace repeated shells with architecturally distinct families in place.
# Footprints and stable gameplay IDs stay fixed; all court door paths are regenerated.
family_height={'PanelFive':46.2,'PanelNine':78,'BrickCourt':48.2,'ModernCourt':57.7,'HistoricCourt':37,'PrivateDuplex':25.4}
for b in buildings:
    if not b.get('Residential') or b['Asset'] in ('PizzaShopHouse','MarketShopHouse'):
        continue
    if b['CourtyardId']=='FactoryHomes':
        family='PrivateDuplex' if b['Z']>375 else 'BrickCourt'
    elif b['CourtyardId'] in ('RailHomes','CosmicCourt'):
        family='PanelNine' if b['X']>=(275 if b['CourtyardId']=='RailHomes' else 300) else 'PanelFive'
    elif b['CourtyardId']=='BoulevardCourt' or b['Id'].startswith('RetailHome') or b['CourtyardId']=='CosmicNeighbors':
        family='ModernCourt'
    elif b['CourtyardId'] in ('HistoricCourt','RiverGarden','ArrivalCourt','TheatreNeighbors') or b['Id'].startswith('Leningrad'):
        family='HistoricCourt'
    else:
        family='BrickCourt'
    # Goal7 street compositions: keep every address/footprint while breaking the
    # repeated modern frontage with a taller end and lower brick transitions.
    if b['Id'] in ('RetailHome0','RetailHome3'):
        family='BrickCourt'
    elif b['Id']=='EastSouth':
        family='PanelNine'
    elif b['Id']=='Leningrad-1_1':
        family='BrickCourt'
    b.update(Asset=family,W=62,D=28,H=family_height[family])
    if b['Id']=='RailHomes-1-1':b['AccessibleEntrance']=True
for c in courts:
    c['Paths']=[]
    for id in c['Members']:
        b=next(b for b in buildings if b['Id']==id)
        front,back=point(b,0,-b['D']/2-2),point(b,0,b['D']/2+2)
        face=-1 if math.dist(front,[c['X'],c['Z']])<math.dist(back,[c['X'],c['Z']]) else 1
        for x in(-b['W']*.19,b['W']*.19):
            origin=point(b,x,face*(b['D']/2+2))
            to=[max(c['X']-c['W']/2+3,min(c['X']+c['W']/2-3,origin[0])),max(c['Z']-c['D']/2+3,min(c['Z']+c['D']/2-3,origin[1]))]
            c['Paths'].append(dict(From=origin,To=to,Building=id))
roads=[
 dict(Name='Волжская улица',Width=28,Points=[[-510,270],[-510,-170],[-455,-330],[-160,-340],[40,-330],[300,-315],[500,-280],[530,-130],[530,270],[-510,270]]),
 dict(Name='Вокзальный бульвар',Width=30,Points=[[40,-330],[40,270]]),
 dict(Name='Улица Куйбышева',Width=30,Points=[[-510,-35],[530,-35]]),
 dict(Name='Торговый проезд',Width=24,Points=[[40,30],[530,30]]),
 dict(Name='Привокзальная петля',Width=24,Points=[[40,270],[40,300],[110,300],[110,350],[160,350],[160,270]]),
 dict(Name='Ленинградская',Width=22,Pedestrian=True,Points=[[-80,-320],[-80,260]]),
]
roads.append(dict(Name='Школьный проезд',Width=24,Points=[[530,270],[530,440]]))
access=[[-445,270,-445,317,16],[-510,135,-410,135,16],[-180,270,-180,296,14],[195,30,195,75,16],[355,30,355,70,18],[530,320,505,320,18],[160,350,160,415,16]]
for i,(x,z,xx,zz,w) in enumerate(access):roads.append(dict(Name='Service'+str(i),Width=w,Service=True,Points=[[x,z],[xx,zz]]))
# All driving school waypoints keep their accepted relative geometry.
course=[dict(title='Сядьте за руль учебной машины',position=[395,3.3,320]),dict(title='Начните движение и езжайте прямо',position=[395,3.3,276]),dict(title='Поверните направо к маркеру',position=[443,3.3,276]),dict(title='Ещё один плавный поворот',position=[460,3.3,320]),dict(title='Остановитесь у линии на 2 секунды',position=[460,3.3,346],stop=True),dict(title='Припаркуйтесь по стрелке и стойте 2 секунды',position=[415,3.3,348],stop=True,direction=[-1,0,0])]
# Existing stable IDs preserve active progression contracts; only art coordinates/titles move.
deliveries=[('frunze18','Исторический двор · Фрунзе, 18',[-286,1,125]),('frunze24','Привокзальный двор · дом 24',[255,1,427]),('gorky16','Театральный квартал · Горького, 16',[-420,1,-112]),('razina22','Космический двор · Разина, 22',[284,1,-94]),('leningrad34','Ленинградская, 34 · Шестёрочка',[-103,1,45]),('kuybyshev56','Бульварный двор · Куйбышева, 56',[134,1,-115])]
stations={k:[x-110,y,z+99]for k,(x,y,z)in dict(SortA=[-359,1,237],SortB=[-311,1,237],Blank=[-359,1,261],Fold=[-343,1,275],Seal=[-318,1,275],Dispatch=[-306,1,258]).items()}
landmarks=[dict(Id='Station',Title='Вокзал Самары',Kind='Station',Position=[0,0,425]),dict(Id='Rocket',Title='Союз · музей',Kind='Rocket',Position=[305,0,-245]),dict(Id='Theatre',Title='Пл. Куйбышева · театр',Kind='Theatre',Position=[-270,0,-135]),dict(Id='Quay',Title='Набережная Волги',Kind='Quay',Position=[-80,0,-400]),dict(Id='Mall',Title='ТЦ ВоваЛэнд',Kind='Mall',Position=[355,0,145]),dict(Id='LocalMall',Title='ТД У Околицы',Kind='Mall',Position=[-410,0,190])]
data=dict(Revision='Goal52AuthoredCity',Name='Самара',Subtitle='Волга · Вокзал · Старый город',Min=[-560,-510],Max=[560,520],NorthAngle=0,Attribution='Авторская игровая карта',Roads=roads,Coast=[[-560,-470],[-260,-465],[-80,-450],[160,-430],[400,-410],[560,-395]],Spawn=[-35,.6,315],SpawnLookAt=[0,75,425],Locations=dict(Depot=[-145,1,326],Dealer=[195,1,105],Garage=[195,1,94],Factory=[-445,1,317],School=[435,1,390]),Parking=dict(Work=[-180,1.8,296],Personal=[195,3.3,75],Training=[380,3.3,320]),ParkingAreas=[dict(Name='CourierParking',X=-142.5,Z=296,W=100,D=17),dict(Name='PersonalParking',X=195,Z=75,W=140,D=26),dict(Name='MallParking',X=355,Z=70,W=150,D=50),dict(Name='LocalParking',X=-410,Z=135,W=110,D=36),dict(Name='StationVisitors',X=160,Z=415,W=70,D=26),dict(Name='SchoolYard',X=430,Z=320,W=150,D=130)],Buildings=buildings,Courtyards=courts,Deliveries=[dict(Id=i,Title=t,Position=p)for i,t,p in deliveries],Stations=stations,Course=course,TrafficJunctions=[[40,-35],[40,270],[530,-35]],TrafficApproaches=[['N','W','S','E'],['N','W','S','E'],['N','W','S']],Landmarks=landmarks,Districts=[dict(Title='Привокзальный',Position=[-285,0,475]),dict(Title='Старый город',Position=[-230,0,95]),dict(Title='Театральный',Position=[-300,0,-175]),dict(Title='Космический',Position=[300,0,-120]),dict(Title='Торговый',Position=[470,0,210])],BusStops=[dict(X=82,Z=323,Yaw=90,Title='Вокзал'),dict(X=-474,Z=100,Yaw=90,Title='Районный торговый комплекс'),dict(X=385,Z=3,Yaw=180,Title='Торговый квартал')])
# Static box check before native geometric/access checks. No automatic deletion to hide conflicts.
def bounds(b):
    a=math.radians(b['Yaw']);w=abs(b['W']*math.cos(a))+abs(b['D']*math.sin(a));d=abs(b['D']*math.cos(a))+abs(b['W']*math.sin(a));return (b['X']-w/2,b['Z']-d/2,b['X']+w/2,b['Z']+d/2)
def intersects(a,b,r):
    lo,hi=0,1
    for k in range(2):
        d=b[k]-a[k]
        if abs(d)<1e-8:
            if not r[k]<=a[k]<=r[k+2]:return False
        else:
            aa,bb=(r[k]-a[k])/d,(r[k+2]-a[k])/d
            lo=max(lo,min(aa,bb));hi=min(hi,max(aa,bb))
            if lo>hi:return False
    return True

def clear_walk(a,b):
    for home in buildings:
        box=bounds(home);r=[box[0]-2.2,box[1]-2.2,box[2]+2.2,box[3]+2.2]
        if intersects(a,b,r):return False
    return True

# Deterministic visibility links from each courtyard gate to a public sidewalk.
# Evaluate existing named streets; never invent a random scatter or delete conflicting homes.
for c in courts:
    center=[c['X'],c['Z']]
    gates=[[c['X']-c['W']/2-6,c['Z']],[c['X']+c['W']/2+6,c['Z']],
           [c['X'],c['Z']-c['D']/2-6],[c['X'],c['Z']+c['D']/2+6]]
    candidates=[]
    for gate in gates:
        if not clear_walk(center,gate):continue
        for road in roads:
            for a,b in zip(road['Points'],road['Points'][1:]):
                for i in range(13):
                    q=[a[0]+(b[0]-a[0])*i/12,a[1]+(b[1]-a[1])*i/12]
                    dx,dz=gate[0]-q[0],gate[1]-q[1];length=math.hypot(dx,dz)
                    if length<.1:continue
                    inset=road['Width']/2+4
                    end=[q[0]+dx/length*inset,q[1]+dz/length*inset]
                    if clear_walk(gate,end):candidates.append((math.dist(center,gate)+math.dist(gate,end),gate,end))
    if not candidates:raise SystemExit('No clear courtyard access: '+c['Name'])
    _,gate,end=min(candidates,key=lambda item:item[0])
    c['Access']=[[round(v,3)for v in gate],[round(v,3)for v in end]]

conflicts=[]
for i,b in enumerate(buildings):
    a=bounds(b)
    for c in buildings[:i]:
        bb=bounds(c);ix=min(a[2],bb[2])-max(a[0],bb[0]);iz=min(a[3],bb[3])-max(a[1],bb[1])
        if ix>.1 and iz>.1:conflicts.append((b['Id'],c['Id'],round(ix,2),round(iz,2)))
if conflicts:raise SystemExit('Resolve building overlaps: '+str(conflicts))
(ROOT/'assets/plans/goal52-city.json').write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')
raw=json.dumps(data,ensure_ascii=False,separators=(',',':'))
(ROOT/'src/shared/world/LandmarkLayout.luau').write_text('--!strict\n\n-- Generated by scripts/build_landmark_city.py. Original authored game geography.\nreturn game:GetService("HttpService"):JSONDecode(\n\t[==['+raw+']==]\n)\n')
print('Authored city:',len(buildings),'buildings,',len(courts),'courtyards;',sum(b.get('Residential',False)for b in buildings),'residences; zero building AABB overlaps')
