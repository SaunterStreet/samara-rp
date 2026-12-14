"""Authored spatial hierarchy for Goal 5.2. This planning pass does not activate a new world."""
import json
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
zones=[
 ('Station',0,425,210,150,'#668da5','Вокзал'),('Arrival',-35,320,170,90,'#d8c7a0','Появление · первая работа'),
 ('Theatre',-250,-255,210,68,'#c6b79d','Театр'),('Square',-250,-135,210,150,'#d1c49f','Площадь Куйбышева'),
 ('Rocket',305,-220,150,105,'#a5b6be','Союз · музей'),('BigMall',325,115,140,90,'#9684a4','Крупный ТЦ'),
 ('LocalMall',-355,190,100,55,'#af9aa9','Районный ТК'),('Dealer',195,130,70,45,'#99aab4','Автосалон'),
 ('Factory',-445,350,80,62,'#a9a69a','Завод'),('School',435,410,64,32,'#b6b996','Автошкола'),
 ('SchoolYard',430,320,150,130,'#c4c3b9','Учебный двор'),
 ('Historic',-245,65,190,140,'#adb995','Исторические дворы'),('Cosmic',300,-105,180,80,'#aabbaa','Космический двор'),
 ('WestHomes',-445,-190,105,180,'#b8c2a7','Жилой квартал'),('FactoryHomes',-285,365,140,150,'#b1bea0','Заводской двор'),
 ('RailHomes',270,355,130,160,'#a9b89c','Привокзальный двор')]
roads=[('OuterLoop',28,[[-510,270],[-510,-170],[-455,-330],[-160,-340],[30,-330],[300,-315],[500,-280],[530,-130],[530,270],[-510,270]]),
 ('StationBoulevard',30,[[30,-330],[30,350],[160,350],[160,270]]),('CultureStreet',30,[[-510,-35],[530,-35]]),
 ('RetailAccess',24,[[30,30],[530,30]]),('LeningradWalk',22,[[-80,-320],[-80,260]])]
plan={'Revision':'Goal52PlanBeforeImplementation','Bounds':[-560,-490,560,510],'Zones':[dict(Id=n,X=x,Z=z,W=w,D=d,Title=t)for n,x,z,w,d,c,t in zones],'Roads':[dict(Name=n,Width=w,Points=p,Pedestrian=n=='LeningradWalk')for n,w,p in roads]}
(ROOT/'assets/plans').mkdir(exist_ok=True)
(ROOT/'assets/plans/goal52-layout.json').write_text(json.dumps(plan,ensure_ascii=False,indent=2)+'\n')
svg=['<svg xmlns="http://www.w3.org/2000/svg" viewBox="-590 -550 1180 1160"><rect x="-590" y="-550" width="1180" height="1160" fill="#f2eddc"/><path d="M-590 -550H590V-400L-590 -450Z" fill="#759eae"/><text x="-530" y="-480" font-family="sans-serif" font-size="25" fill="#fff">ВОЛГА · ПРОЕКТНАЯ СХЕМА</text>']
for n,w,pts in roads:
 svg.append('<polyline points="'+' '.join(str(x)+','+str(z)for x,z in pts)+'" fill="none" stroke="'+('#c7ad7e'if n=='LeningradWalk'else'#68747a')+'" stroke-width="'+str(w)+'" stroke-linejoin="round"/>')
for n,x,z,w,d,c,t in zones:
 svg.append(f'<rect x="{x-w/2}" y="{z-d/2}" width="{w}" height="{d}" rx="3" fill="{c}" stroke="#596768"/><text x="{x}" y="{z}" text-anchor="middle" font-family="sans-serif" font-size="12" fill="#223740">{t}</text>')
svg.append('<circle cx="-35" cy="315" r="8" fill="#b35537"/><text x="-530" y="555" font-family="sans-serif" font-size="16">Авторская композиция, не географический план. Габариты уточняются по моделям.</text></svg>')
(ROOT/'assets/plans/goal52-layout.svg').write_text('\n'.join(svg))
print('Planning diagram saved; production DistrictMap unchanged')
