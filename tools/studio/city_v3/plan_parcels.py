"""Place approved palette footprints against actual street and yard frontages."""
import json
import math
import random
from pathlib import Path
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
from shapely.prepared import prep

folder = Path(__file__).resolve().parent
rng = random.Random(261126)
network = json.loads((folder / "network.json").read_text())
palette = {name: {"size": size} for name, size in json.loads((folder / "palette-dimensions.json").read_text()).items()}
roads = {r["id"]: (LineString(r["points"]), network["profiles"][r["profile"]], r["profile"]) for r in network["streets"]}
corridors = [line.buffer(width / 2 + walk + 2) for line, (width, walk), _ in roads.values()]
corridors += [box(-1542,-480,-169,477),box(*network["drivingYard"]["bounds"])]
excluded = prep(unary_union(corridors))
occupied = {}
districts = {}
spec = {"sites": {}, "addresses": [], "spaces": {}, "zones": [], "lights": [], "rooms": {},
        "labels": {}, "mapLabels": []}
watches = {}
def short(*values):
    return [round(float(v),3) for v in values]
def extent_keys(g):
    x,z,xx,zz=g.bounds
    return [(i,j) for i in range(math.floor(x/100), math.floor(xx/100)+1) for j in range(math.floor(z/100),math.floor(zz/100)+1)]
def free(g):
    return not excluded.intersects(g) and not any(o.intersects(g) for key in extent_keys(g) for o in occupied.get(key, []))
def reserve(g):
    for key in extent_keys(g):
        occupied.setdefault(key, []).append(g)
def area(cx,cz,nx,nz,w,d):
    return Polygon([(cx+a*nz*w/2+b*nx*d/2,cz-a*nx*w/2+b*nz*d/2) for a,b in [(-1,-1),(1,-1),(1,1),(-1,1)]])
def obj(district, name, x,z, nx,nz, **details):
    r={"name":name,"at":short(x,z),"face":short(nx,nz),**details}
    districts.setdefault(district,[]).append(r)
    return r
def frame(x,z,nx,nz):
    return short(x,z,math.degrees(math.atan2(nx,-nz)))
def street(ref,t,side):
    line,(width,walk),profile=roads[ref]
    t=max(1,min(t,line.length-1))
    pt=line.interpolate(t)
    prev,nxt=line.interpolate(t-.7),line.interpolate(t+.7)
    dx,dz=nxt.x-prev.x,nxt.y-prev.y
    mag=math.hypot(dx,dz)
    return pt.x,pt.y,-side*dz/mag,side*dx/mag,width/2+walk
def near(ref,x,z):
    return roads[ref][0].project(Point(x,z))
def furniture(district,name,x,z,nx=0,nz=1,scale=1, lamp=False):
    w,_,d=palette[name]["size"]
    g=area(x,z,nx,nz,max(.8,w*scale),max(.8,d*scale)).buffer(.6)
    if not free(g):return False
    reserve(g)
    obj(district,name,x,z,nx,nz,scale=round(scale,3))
    if lamp: spec["lights"].append({"id":"Light%03d"%len(spec["lights"]),"frame":frame(x,z,nx,nz)})
    return True
def build(district,name,ref,t,side,offset, id=None, room=None, label=None, residential=False, scale=1):
    x,z,ax,az,edge=street(ref,t,side)
    w,h,d=palette[name]["size"]
    # The slab houses imported lengthwise have their balcony elevations along local X.
    flank=d>w*1.55 and (name.startswith('panel-') or name in ['khrushchevka-5','Night_warehouse','brick-yard-garage'])
    w,d=(d*scale,w*scale) if flank else (w*scale,d*scale)
    yaw=rng.uniform(-.035,.035) if district not in ('Private','Village') else rng.uniform(-.14,.14)
    nx,nz=-ax*math.cos(yaw)+az*math.sin(yaw),-ax*math.sin(yaw)-az*math.cos(yaw)
    cx,cz=x+ax*(edge+offset+d/2),z+az*(edge+offset+d/2)
    footprint=area(cx,cz,nx,nz,w,d)
    approach=LineString([(x+ax*(edge+2.5),z+az*(edge+2.5)),(cx+nx*d/2,cz+nz*d/2)]).buffer(4,cap_style=2)
    if not free(footprint.buffer(3)) or not free(approach): return False
    reserve(footprint.buffer(3));reserve(approach)
    bx,bz=(nz,-nx) if flank else (nx,nz)
    doorX,doorZ=cx+nx*(d/2+1.75),cz+nz*(d/2+1.75)
    rec=obj(district,name,cx,cz,bx,bz,scale=scale,corners=[short(*q) for q in list(footprint.exterior.coords)[:4]],
        door=short(doorX,doorZ),path=short(x+ax*(edge+.2),z+az*(edge+.2)),wide=66 if id=="Hall" else (9 if id else 5))
    if id:
        rec["id"]=id
        spec["sites"][id]=frame(doorX,doorZ,nx,nz)
        if room:spec["rooms"][id]=room
        if label:spec["labels"][id]=label
        watches.setdefault(district, [short(doorX+nx*40+nz*35,5.5,doorZ+nz*40-nx*35),short(cx,8,cz)])
    if residential:
        rn=len(spec["addresses"])+1
        k="Porch%03d"%rn
        park=frame(x+ax*(edge-roads[ref][1][1]-4),z+az*(edge-roads[ref][1][1]-4),nz,-nx)
        address={"id":k,"label":label or f"{local_names.get(ref,'Садовая улица')}, дом {rn}",
                 "door":frame(doorX,doorZ,nx,nz),"curb":park}
        if residential in ('ApartmentKhrushchev','ApartmentPanel','ApartmentModern') and not id:address['room']=residential
        spec["addresses"].append(address)
        for sign,nameP in ((1,"In_Wheeled_Bin_02"),(-1,"Night_postbox_russian")):
            if sign<0 or rn%3==1:
                px,pz=x+ax*(edge+7)+sign*nz*9,z+az*(edge+7)-sign*nx*9
                if furniture(district,nameP,px,pz,nx,nz):
                    address["bin" if sign>0 else "mail"]=frame(px+nx*2,pz+nz*2,nx,nz)
    if id in ('Garage','Impound','CarCourier','Taxi','Sanitation','Dealer'):
        # Reserve independent parking aprons, aligned to the frontage, clear of door and lane.
        kind={"Garage":"Personal","Dealer":"Dealer"}.get(id,id)
        for i in (-1,1):
            px,pz=x+ax*(edge+17)+i*nz*max(22,min(w*.34,34)),z+az*(edge+17)-i*nx*max(22,min(w*.34,34))
            g=area(px,pz,nx,nz,15,21)
            if free(g):
                reserve(g);obj(district,"@Apron",px,pz,nx,nz,size=[15,21])
                spec["spaces"].setdefault(kind,[]).append(frame(px,pz,nz,-nx))
    return True
local_names={"Merchant":"Купеческая улица","GardenRing":"Садовое кольцо","Housing":"Жилая улица","OldMarket":"Рыночная улица","Theatre":"Театральная улица","QuayWalk":"Волжская набережная","Dacha":"Дачная улица","SchoolStreet":"Школьная улица","LilacYard":"Сиреневый двор","PoplarYard":"Тополиный двор","NewEstateYard":"Новый двор","MillStreet":"Мельничная улица","SouthBank":"Южная улица"}
def landmark(district,name,id,ref,x,z,side,offset,room=None,label=None,res=False):
    t=near(ref,x,z)
    for dt in [0,18,-18,37,-37,65,-65,105,-105,155,-155,218,-218,315,-315]:
        for s in [side,-side]:
            if build(district,name,ref,t+dt,s,offset,id,room,label,res):
                return
    raise ValueError(("Участок занят",id,ref))
landmark("Historic","Center_Stalinka_Corner","Hall","OldMarket",395,-253,-1,49,label="Городская управа")
landmark("Historic","Center_Cafe_Terrace","Cafe","OldMarket",485,-278,1,17,"Cafe","Кафе на Рыночной")
landmark("Historic","Night_post_office_Sage","Postal","Merchant",159,-393,1,19,"PostOffice")
landmark("Historic","Center_Market","Grocery","Merchant",180,278,1,19,"Grocery")
landmark("Business","car-showroom","Dealer","Exchange",1039,-385,-1,43,"Dealer")
landmark("Business","Center_Hospital","Clinic","Theatre",858,401,-1,29,"Clinic")
landmark("Business","Center_Police","Police","MillStreet",1470,304,1,20,"Police")
landmark("Business","GasStation_Lakoil","Fuel","StationLink",1820,128,1,30,label="АЗС «Лакойл»")
landmark("Business","Night_site_cabin","Taxi","StationLink",1300,75,1,38,label="Диспетчерская такси")
landmark("Industrial","Depot_Tram","Tram","TramAvenue",2240,-684,1,29,label="Трамвайное депо")
landmark("Industrial","Depot_Bus","Bus","Workshops",2400,-518,-1,37,label="Автобусный парк")
landmark("Industrial","Night_hangar","Trolley","WorksYard",2000,-398,-1,21,label="Троллейбусный парк")
landmark("Industrial","Factory_Workshop","Minibus","WorksYard",2150,-405,1,20,label="Диспетчерская маршруток")
landmark("Industrial","Night_warehouse","CarCourier","GarageLane",1955,-106,-1,41,"Workshop","Склад доставки")
landmark("Industrial","Night_site_cabin","Construction","Foundry",1720,-340,1,32,label="Стройплощадка")
landmark("Industrial","Factory_Workshop","Mechanic","GarageLane",2090,-115,1,30,"Mechanic")
landmark("Industrial","Night_metal_garage","Impound","GarageLane",2130,-119,-1,46,label="Штрафстоянка")
landmark("Industrial","In_Abandoned_Soviet_Barn","Sanitation","Foundry",1783,-557,1,45,label="Коммунальный двор")
landmark("Residential","brick-yard-garage","Garage","SouthBank",581,1157,1,41,label="Гаражный кооператив")
landmark("Residential","Night_school_Sand","School","SchoolStreet",-490,930,1,18,"DrivingSchool","Автошкола")
landmark("Residential","In_Post_Soviet_Modular_House","ApartmentKhrushchev","LilacYard",469,782,1,15,"ApartmentKhrushchev","Сиреневый двор, дом 1",True)
landmark("Residential","In_Soviet_Block_Apartment","ApartmentPanel","PoplarYard",900,1040,-1,20,"ApartmentPanel","Тополиный двор, дом 1",True)
landmark("Residential","panel-9-121","ApartmentModern","NewEstateYard",1510,1040,1,22,"ApartmentModern","Новый двор, дом 1",True)
# Each street has its own rhythm, local palette, breaks for squares, pocket gardens and yards.
old=["Center_Merchant_Brick","Center_Merchant_Corner","stalinka","Center_Stalinka_Avenue","In_Post_Soviet_Modular_House","Center_Stalinka_Corner"]
biz=["Center_Stalinka_Corner","In_House_Aparment_Russia","Center_Mall","panel-9-box","Center_Stalinka_Avenue","panel-9-121"]
low=["In_Post_Soviet_Modular_House","khrushchevka-small","In_Soviet_Block_Apartment","In_House_Aparment_Russia"]
tall=["panel-9-121","panel-9-box","In_Soviet_Flats","panel-9-pivdennyy","In_Russian_Soviet_Panel_House_Panelka"]
houses=["Night_house_wood_gable_Sand","Night_house_wood_old","Night_house_brick","Night_brick_country_house","Night_house_wood_ornate","Night_house_dacha_Sage","In_Soviet_Summer_Cottage_Dacha","Night_house_wood_porch","Night_house_wood_forest"]
factory=["Night_warehouse","In_Abandoned_Soviet_Barn","Factory_Workshop","Night_metal_garage","In_Soviet_Electrical_Substation_Old"]
def character(ref,x,z):
    if ref=="FerryRoad": return "Village",houses,(26,44),False
    if ref in ("BeachWalk","QuayWalk","BeachAccess","PierAccess","RiversideHighway","SchoolAccess"):return None
    if ref=="Wharf": return ("Embankment",old if x<1300 else houses,(15,38),False)
    if ref=="WestGate" or (x<-950 and z>470):return "Private",houses,(12,30),False
    if z>485:
        if x<700:return "Residential",low,(13,32),"ApartmentKhrushchev"
        return "Residential",tall,(17,43),"ApartmentModern" if x>1320 else "ApartmentPanel"
    if x>1695:return "Industrial",factory,(14,36),False
    if x>790:return "Business",biz,(15,32),False
    return "Historic",old,(7,20),False
for ref,(line,_,profile) in roads.items():
    for side in [-1,1]:
        t=rng.uniform(37,75);last=None
        while t<line.length-28:
            x,z,_,_,_=street(ref,t,side)
            group=character(ref,x,z)
            if not group:break
            if ref=='FerryRoad' and (side==-1 or t<180 or t>380):t+=80;continue
            # Open the beach side of the road and keep the station forecourt in view.
            if ref=="Wharf" and side<0:t+=85;continue
            district,models,gaps,room=group
            possible=[n for n in models if n!=last];rng.shuffle(possible)
            success=False
            for name in possible[:4]:
                if build(district,name,ref,t,side,rng.uniform(*gaps),residential=(room if rng.random()<.18 else False)):
                    last=name;success=True;break
            t+= (max(palette[last]["size"][0],30)*.66+rng.uniform(27,66)) if success else rng.uniform(19,31)
# Plant the occupied parcels in small, uneven groups. A house gets an orchard
# or a low fence; service yards get loading equipment; never occupy the walkway.
for district, rows in list(districts.items()):
    for lot in list(rows):
        if 'corners' not in lot: continue
        x,z=lot['at']; dx,dz=lot['door'][0]-x,lot['door'][1]-z
        dist=math.hypot(dx,dz);nx,nz=dx/dist,dz/dist
        width=math.dist(lot['corners'][0],lot['corners'][1])
        if district in ('Private','Village'):
            names=['Night_picket_fence','Tree_Birch','Night_well','Bush_Spreading','Night_bathhouse_log','Night_shed']
        elif district=='Industrial':
            names=['Night_loading_ramp','Night_shipping_container','wooden_crate_02','metal_tool_chest','Night_transformer']
        else:
            names=['Night_bench_wood','Tree_Maple','Bush_Spreading','Night_soviet_bin','Tree_Birch','shrub_02']
        for j in range(4 if district not in ('Industrial','Private') else 5):
            sign=(-1 if j%2==0 else 1)
            lateral=sign*(width/2+rng.uniform(5,18))
            longitudinal=rng.uniform(-dist*.78,dist*.92)
            item=rng.choice(names)
            furniture(district,item,x+nz*lateral+nx*longitudinal,z-nx*lateral+nz*longitudinal,nx,nz,rng.uniform(.88,1.1))
def landscape(name,ref,step,kind):
    line=roads[ref][0]
    for side in [-1,1]:
        t=rng.uniform(6,45)
        while t<line.length:
            x,z,ax,az,edge=street(ref,t,side)
            if kind=="lamp": choices=["In_Moscow_Lamp_Post" if name in ("Historic","Embankment") else "street_lamp_01"]; offset=3.5
            elif kind=="green":choices=["Tree_Maple","Tree_Birch","Tree_Poplar","Bush_Spreading"];offset=rng.uniform(11,23)
            else:choices=["Night_bench_park","Night_soviet_bin","Night_bench_wood"];offset=6
            n=rng.choice(choices)
            furniture(name,n,x+ax*(edge+offset),z+az*(edge+offset),ax,az,rng.uniform(.88,1.09),kind=="lamp")
            t+=step*rng.uniform(.78,1.21)
for ref,(line,_,profile) in roads.items():
    if ref in ("RiversideHighway","FerryRoad","SchoolAccess"):continue
    x,z,*_=street(ref,line.length*.5,1)
    kind=character(ref,x,z)
    district=kind[0] if kind else "Embankment"
    landscape(district,ref,94 if profile!="YD2" else 130,"lamp")
    landscape(district,ref,62 if district!="Industrial" else 145,"green")
    if district in ("Embankment","Historic") or "Yard" in ref:
        landscape(district,ref,101,"bench")
# Yard furniture is grouped around play and resting areas, away from door walkways.
for ref,locations in {"LilacYard":[(445,823),(440,839)],"PoplarYard":[(869,987),(892,977)],"NewEstateYard":[(1534,993),(1550,990)],"TanneryLane":[(356,327)]}.items():
    for cx,cz in locations:
        for i,name in enumerate(["Night_swings","Night_slide_playground","Night_bench_wood","Tree_Birch","Night_carousel","Night_soviet_bin","Night_clothesline"]):
            a=i*2.399+cx
            furniture("Residential" if ref!="TanneryLane" else "Historic",name,cx+math.cos(a)*16,cz+math.sin(a)*16,math.cos(a),math.sin(a))
for district,ref,n,labels in [('Historic','OldMarket',4,'Рыночная'),('Business','Theatre',3,'Театральная'),('Embankment','QuayWalk',6,'Набережная'),('Residential','SouthBank',5,'Южная')]:
    line,(w,walk),_=roads[ref]
    for i in range(n):
        t=line.length*(i+.5)/n
        x,z,ax,az,edge=street(ref,t,1)
        spec['zones'].append({'id':f'{ref}{i+1}','frame':frame(x+ax*(edge-max(1,walk/2)),z+az*(edge-max(1,walk/2)),az,-ax),'size':[3,3,16]})
    x,z,*_=street(ref,line.length*.5,1)
    spec['mapLabels'].append({'id':ref,'label':labels,'frame':frame(x,z,0,1)})
# The dedicated service moped departs at the owner's existing pizza car park.
spec['spaces']['Work']=[[-810,183,90]]
for kind in ['Personal','Impound','CarCourier','Taxi','Sanitation','Dealer']:
    if not spec['spaces'].get(kind): raise ValueError(('No escape space',kind))
spec["rooms"].update(dict.fromkeys(["Tram","Bus","Trolley","Minibus","Taxi"],"DispatchOffice"))
spec["rooms"].update(dict.fromkeys(["Garage","Impound","Sanitation","Construction"],"YardOffice"))
spec["rooms"].update(Hall="CityHall",Fuel="FuelShop",CarCourier="FreightOffice")
cameras={"Historic":[[440,7,-231],[390,12,-291]],"Business":watches["Business"],"Residential":watches['Residential'],"Industrial":watches["Industrial"],"Embankment":[[-620,6,-1260],[-465,6,-1254]],"Private":[[-1517,6,790],[-1524,9,881]],"Village":[[783,6,-2661],[688,9,-2672]]}
# Keep poles and their corresponding night lights behind the transit boarding curb.
for revision in network["bayLamps"]:
    items = districts[revision["district"]]
    lamp = next(o for o in items if o["name"] == "street_lamp_01" and o["at"] == revision["from"])
    light = next(entry for entry in spec["lights"] if entry["id"] == revision["id"])
    assert light["frame"][:2] == revision["from"]
    lamp["at"] = revision["to"]
    light["frame"][:2] = revision["to"]
output={'districts':[{'id':k,'objects':v,'camera':cameras[k]} for k,v in districts.items()],'spec':spec}
(folder/'districts.json').write_text(json.dumps(output,ensure_ascii=False,separators=(',',':'))+'\n')
print({k:(sum('corners' in o for o in v),len(v)) for k,v in districts.items()},len(spec['addresses']),len(spec['lights']))
