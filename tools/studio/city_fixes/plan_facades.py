"""Generate a frontage schedule from the original parcel polygons and owner-authored roads."""
import json
import math
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
ORIG = HERE.parent / "city_v3"
PLAN = json.loads((ORIG/"districts.json").read_text())
STREETS = json.loads((ORIG/"network.json").read_text())
DIM = json.loads((ORIG/"palette-dimensions.json").read_text())
ADDRESSES = {tuple(a["door"][:2]): a for a in PLAN["spec"]["addresses"]}
import sys
sys.path.insert(0,str(ORIG))
from street_names import NAMES
FUNCTIONS = dict(Postal=("Center_Merchant_Brick",0,1.05,"ПОЧТА","Городская почта"), Cafe=("Center_Cafe",0,.93,"ШОКОЛАДКА","Кофейня"),
 Dealer=("Center_Mall",0,.92,"ВОЛНАРИЙ","Автосалон"), Mechanic=("Night_metal_garage",0,.85,"АВТОСЕРВИС","Волнарий · мастерская"),
 Tram=("In_Abandoned_Soviet_Barn",0,1.18,"ТРАМВАЙНОЕ ДЕПО","Линейная служба"),
 Bus=("Night_warehouse",90,.82,"АВТОБУСНЫЙ ПАРК","Служба движения"),
 Trolley=("In_Abandoned_Soviet_Barn",0,1.47,"ТРОЛЛЕЙБУСНЫЙ ПАРК","Техническая служба"),
 Minibus=("Night_house_brick",0,.88,"МАРШРУТНЫЕ ТАКСИ","Диспетчерская"))
LABELS = dict(Hall=("ГОРОДСКАЯ УПРАВА","Приёмная"),Grocery=("ШЕСТЁРОЧКА","Продукты"),Clinic=("ПОЛИКЛИНИКА","Регистратура"),
 Police=("ПОЛИЦИЯ","Дежурная часть"),Fuel=("ЛАКОЙЛ","Магазин АЗС"),Taxi=("ИНДЕКС ТАКСИ","Диспетчерская"),
 CarCourier=("АВТОДОСТАВКА","Экспедиция"),Construction=("СТРОИТЕЛЬНЫЙ УЧАСТОК","Контора"),
 Impound=("ШТРАФСТОЯНКА","Выдача машин"),Sanitation=("КОММУНАЛЬНАЯ СЛУЖБА","Диспетчерская"),
 Garage=("ГАРАЖИ","Правление"),School=("АВТОШКОЛА","Учебный класс"))
PROTECTED={("Historic","stalinka_083"),("Residential","In_Russian_Soviet_Panel_House_Panelka_205"),("Residential","In_Post_Soviet_Modular_House_109")}
HIST=["Center_Merchant_Corner","stalinka","Night_brick_country_house","Center_Stalinka_Avenue","Center_Merchant_Brick","Center_Stalinka_Corner"]
RES=["In_Soviet_Block_Apartment","In_House_Aparment_Russia","In_Soviet_Panel_House_Ussr","stalinka","panel-9-box","In_Nine_Story_Building_Of_The_Post_Soviet","Night_brick_country_house"]
HOUSES=["Night_house_wood_gable","Night_house_dacha","Night_house_wood_ornate","Night_house_brick","Night_house_wood_old","In_Soviet_Summer_Cottage_Dacha"]
IND=["Night_metal_garage","In_Soviet_Electrical_Substation_Old","In_Abandoned_Soviet_Barn","Factory_Workshop"]
def street_for(o):
    data=[]
    x,z=o["path"];nx,nz=o["door"][0]-x,o["door"][1]-z
    norm=math.hypot(nx,nz)
    for street in STREETS["streets"]:
        if street["id"] not in NAMES:continue
        travelled=0
        for a,b in zip(street["points"],street["points"][1:]):
            dx,dz=b[0]-a[0],b[1]-a[1]; length=math.hypot(dx,dz)
            t=max(0,min(length,((x-a[0])*dx+(z-a[1])*dz)/length))
            u,v=a[0]+dx*t/length,a[1]+dz*t/length
            gap=math.hypot(x-u,z-v);w,walk=STREETS["profiles"][street["profile"]]
            score=abs(gap-w/2-walk)+18*abs((nx*dx+nz*dz)/(length*max(0.01,norm)))
            side=int(dx*(z-v)-dz*(x-u)<0)
            data.append((score,street["id"],side,travelled+t))
            travelled+=length
    return min(data)[1:]
def fits(source,width,depth):
    w,_,d=DIM[source];return max((min(1.01,width/x,depth/z),rot) for x,z,rot in ((w,d,0),(d,w,90)))
rows=[];groups=defaultdict(list);taken=defaultdict(set); next_no=defaultdict(lambda:1)
for district in PLAN["districts"]:
 for i,o in enumerate(district["objects"],1):
    if not o.get("corners"):continue
    street,side,t=street_for(o);cs=o["corners"];width=math.dist(cs[0],cs[1]);depth=math.dist(cs[1],cs[2])
    dx,dz=o["door"][0]-o["at"][0],o["door"][1]-o["at"][1];m=math.hypot(dx,dz)
    id=o.get("id");a=ADDRESSES.get(tuple(o["door"]));name=f'{id or o["name"]}_{i:03}'
    row=dict(zone=district["id"],name=name,source=o["name"],door=o["door"],walk=o["path"],out=[round(dx/m,5),round(dz/m,5)],
        road=street,side=side,chain=round(t,1),width=round(width,2),depth=round(depth,2),tone=(i*7+int(t/100))%7+1)
    if a:
        row["address"]=a["id"];row["number"]=int(a["label"].rsplit(" ",1)[1])
        row["streetName"]=a["label"].split(",")[0];taken[row["streetName"]].add(row["number"])
        row["portal"]=id or a["id"]
    if id in FUNCTIONS:
        new,turn,scale,title,sub=FUNCTIONS[id];row.update(new=new,turn=turn,scale=scale,title=title,sub=sub,portal=id)
    elif id in LABELS:
        title,sub=LABELS[id];row.update(title=title,sub=sub,portal=id)
    if a or (not id and district["id"]!="Industrial" and o["name"] not in ("Center_Mall","Night_school_Sand","brick-yard-garage")):
        row["streetName"]=row.get("streetName",NAMES[street])
    rows.append(row);groups[street,side].append(row)
for group in groups.values():
 group.sort(key=lambda r:r["chain"]);history=[]
 for i,r in enumerate(group):
    src=r["source"];z=r["zone"];sequence=(len(history)>=2 and history[-2:]==[src,src])
    replace=src=="In_Post_Soviet_Modular_House" or sequence or src in ("khrushchevka-small","Center_Merchant_Brick") and (i+r["side"])%3==0
    if replace and not r.get("title") and (r["zone"], r["name"]) not in PROTECTED:
        options=IND if z=="Industrial" else HOUSES if z in ("Private","Village") else HIST if z in ("Historic","Embankment") else RES
        choices=[]
        for j in range(len(options)):
            cand=options[(i*3+j+r["side"])%len(options)]
            if cand==src or cand in history[-2:]:continue
            scale,turn=fits(cand,r["width"],r["depth"])
            if scale>=.53:choices.append((scale>=.69,-j,cand,turn,scale))
        if choices:
            _,_,cand,turn,scale=max(choices);r.update(new=cand,turn=turn,scale=round(scale,4))
    if (z,r["name"])==("Historic","In_Post_Soviet_Modular_House_109"):
        source="Night_brick_country_house"
        scale,turn=fits(source,r["width"],r["depth"])
        r.update(new=source,scale=round(scale,4),turn=turn)
    if (r["zone"],r["name"])==("Residential","In_Post_Soviet_Modular_House_109"):r["protectedSource"]="In_Soviet_Block_Apartment"
    elif r["name"]=="In_Russian_Soviet_Panel_House_Panelka_205":r["protectedSource"]="In_House_Aparment_Russia"
    result=r.get("new",r.get("protectedSource",src));history.append(result)
    if r.get("streetName") and "number" not in r:
        key=r["streetName"];n=next_no[key]
        if n%2!=r["side"]:n+=1
        while n in taken[key]:n+=2
        taken[key].add(n);next_no[key]=max(next_no[key],n-1);r["number"]=n
    if r.get("streetName") and (i==0 or i==len(group)-1 or i%5==2):r["corner"]=True
out=Path("build/city_fixes/facade-plan.json");out.parent.mkdir(exist_ok=True,parents=True)
out.write_text(json.dumps(rows,ensure_ascii=False,separators=(",",":")))
print(f"{len(rows)} plots; {sum('new' in r for r in rows)} replacements; {sum('number' in r for r in rows)} addressed; {sum('portal' in r for r in rows)} entrances")
