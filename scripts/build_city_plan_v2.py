# -*- coding: utf-8 -*-
"""Reproducible planning only. Never reads a Studio place or changes native roads."""
import json,math,hashlib,copy
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];S=.28
BASE=ROOT/'assets/plans/city-plan-v1.json'
if not BASE.exists():BASE.write_bytes((ROOT/'.research/scale-city-v2/baseline/docs/city_plan.json').read_bytes())
D=json.loads(BASE.read_text());D.update(version=2,date='11.11.2026',title='Samara RP · генплан v2 от реальных габаритов',plot_grid_stud=.5)

def rnd(x):return round(x,3)
def load(name,cat='buildings'):
 f=ROOT/'assets/sources'/cat/name;d=json.loads((f/'prepared.json').read_text());b=d['bounds_m'];bbox=[b[0]/S,-b[4]/S,b[3]/S,-b[1]/S]
 if name=='Vokzal_Samara':bbox=[-270,-95,270,95]
 dim=[bbox[2]-bbox[0],(b[5]-b[2])/S,bbox[3]-bbox[1]]
 return {'palette':name,'category':cat,'bounds_local_xz':[rnd(x)for x in bbox],'dimensions_stud_y_up':[rnd(x)for x in dim],'triangles':d['triangles'],'parts':len(d['parts']),'fbx_sha256':hashlib.sha256((f/(name+'.fbx')).read_bytes()).hexdigest()}

def rotated(b,yaw):
 a=math.radians(yaw);c,s=math.cos(a),math.sin(a);pts=[(c*x+s*z,-s*x+c*z)for x in [b[0],b[2]]for z in[b[1],b[3]]]
 return [min(p[0]for p in pts),min(p[1]for p in pts),max(p[0]for p in pts),max(p[1]for p in pts)]
def placed(name,x,z,yaw,plot,facade,**kw):
 a=load(name);b=rotated(a['bounds_local_xz'],yaw);a.update(id=plot,plot=plot,position=[rnd(x),0,rnd(z)],yaw_deg=yaw,facade=facade,bounds_world_xz=[rnd(b[0]+x),rnd(b[1]+z),rnd(b[2]+x),rnd(b[3]+z)],**kw);return a
plots={p['id']:p for p in D['plots']};D['source_measurement_note']='FBX bounds after part A, metres / 0.28. Native Palette names and import are NOT VERIFIED. Building parcels use 0.5 stud, road centres retain 38 stud.'
D['built_locks']={'station':{'palette':'Vokzal_Samara','position':[-760,0,-247],'yaw_deg':180,'bounds_world_xz':[-1030,-342,-490,-152],'front':'south +Z','unchanged':True},'frame_R2':{'center_x':[-1520,-304],'center_z':[-456,456],'width':38,'asphalt':24,'sidewalk_each':7},'Privokzalnaya':{'id':'S0','tile_centres_x':[-1292,-190],'tile_pitch':38,'axis_z':152,'physical_x_edges':[-1311,-171],'total_width':38,'physical_z_edges':[133,171],'east_frame_cross':[-304,152],'cross_piece':'R2_Cross','native_baked_folder':'City/Roads/Baked_Stage1','original_pieces':'ServerStorage/_RoadPieces'},'road_lattice':{'origin':[-1520,-456],'pitch':38},'source':'Explicit owner clarification, 11.11.2026; native place was not opened'}
for r in D['roads']:
 if r['id']=='S0':r.update(points=[[-1292,152],[-190,152]],reserve=38,note='Built. Physical edges -1311..-171; points are tile CENTRES, no extra end tile.')
 if r['id']=='LU1':r.update(reserve=38,note='Built outer frame, total width 38 = asphalt 24 + sidewalks 7+7. Do not move.')
first=[placed('Vokzal_Samara',-760,-247,180,'ST','юг +Z → Привокзальная / площадь',built=True)]
x=-1060
for id,name,yaw,title in [('PH','Center_Merchant_Brick',180,'Связист'),('BN','Center_Bank',180,'Сбор'),('CU','DudoPizza',0,'Дудо Пицца'),('FW','Factory_Workshop',180,'Учебный цех'),('DO','khrushchevka-small',180,'Общежитие')]:
 m=load(name);b=rotated(m['bounds_local_xz'],yaw);xx=x-b[0];zz=173-b[1];a=placed(name,xx,zz,yaw,id,'север −Z → Привокзальная',built=False,brand=title,frontage_setback_stud=2,frontage_reference='outer occupied facade/portico/canopy; building-door plane may be recessed');first.append(a)
 bb=a['bounds_world_xz'];plots[id].update(title=title,models=[name],rect=[math.floor(bb[0]*2)/2,171,math.ceil(bb[2]*2)/2,math.ceil((bb[3]+30)*2)/2],measured_models=[m],program={'building_count':1,'rear_yard_depth_stud':30,'street_setback_stud':2,'note':'Shared rear access and courtyard, not an extra 38-stud gap around every building.'});x=bb[2]+2
plots['ST'].update(rect=[-1050,-380,-470,-152],models=['Vokzal_Samara'],measured_models=[load('Vokzal_Samara')],note='Built station fixed at -1030..-490 / -342..-152. North 38-stud strip -380..-342 reserved for future station track; no imported geometry changed.')
# Entry points come from actual exported doorway metadata, transformed exactly like models.
entries={}
for a in first:
 f=ROOT/'assets/sources/buildings'/a['palette'];p=json.loads((f/'prepared.json').read_text());q=p['entrances'][0];local=[q['center_x']/S,-q.get('front_y_blender',q.get('front_y',0))/S]
 b=rotated([*local,*local],a['yaw_deg']);entries[a['plot']]=[rnd(a['position'][0]+b[0]),rnd(a['position'][2]+b[1])];a['entry_world']=[entries[a['plot']][0],.8 if a['plot']=='ST'else .5,entries[a['plot']][1]]
# Station hall spawn/paperwork lies inside its existing open hall; other jobs remain TODO markers.
for m in D['markers']:
 id=m['plot']
 if id in entries:
  e=entries[id]
  if 'Spawn'in m['name']:m['point']=[-760,0,0]
  elif id=='ST':m['point']=[e[0],.8,e[1]-10 if any(t in m['name']for t in ['Interact','Photo'])else e[1]]
  else:m['point']=[e[0],.5,e[1]+(6 if 'Interact'in m['name']else 0)]
# Distribute work stations inside actual workshop rather than copying old coordinates in the plaza.
f=next(a for a in first if a['plot']=='FW');fx,fz=f['position'][0],f['position'][2]
for m in D['markers']:
 if m['plot']=='FW'and m['name'].startswith('TODO_Factory_')and not any(t in m['name']for t in['Entrance','Interact']):
  key=m['name'].split('_')[-1];i=['SortA','SortB','Blank','Fold','Seal','Dispatch'].index(key);m['point']=[rnd(fx-10+(i%3)*10),.5,rnd(fz-3+(i//3)*10)]
for m in D['markers']:
 if m['name']=='TODO_Bank_Operator':m['point']=[entries['BN'][0],.5,entries['BN'][1]+8]
 if m['name']=='TODO_Bank_ATM':m['point']=[entries['BN'][0]-10,.5,entries['BN'][1]+2]
 if m['name']=='TODO_Depot_Loading':m['point']=[first[3]['position'][0]-22,1,first[3]['position'][2]-22.5]
 if m['name']=='TODO_Depot_WorkBay':m['point']=[first[3]['position'][0]-22,.5,first[3]['position'][2]+8]
 if m['name']=='TODO_Minibus_Entrance':m['point']=[-1102,0,126]
D['walks']=[]
for id,plot,title in [('passport','ST','Паспорт'),('bank','BN','Сбор'),('phone','PH','Связист'),('courier','CU','Дудо Пицца · курьер'),('factory','FW','Учебный цех')]:
 e=entries[plot]
 pts=[[-760,0],[e[0],0],[e[0],e[1]]]if plot=='ST'else[[-760,0],[-836,0],[-836,133],[-836,167.5],[e[0],167.5],e]
 D['walks'].append({'id':id,'title':title,'points':pts,'crossing_delay_s':0 if plot=='ST'else 4,'max_s':40,'status':'calculated only; proposed crosswalk at x=-836, native input not tested'})
# A human-scale plaza is separate from the later Kuibyshev Square.
D['plots'].append({'id':'VS','title':'Привокзальная площадь','rect':[-1048,-150,-472,131],'district':'historic','phase':1,'models':[],'kind':'outdoor','note':'Pedestrian plaza connecting the built station to the built street. Two planted islands, clear central path; no large new slab over existing station geometry.'})
# Resize all other building parcels from measured model groups within their old envelopes.
counts={'AP':(3,3),'PN':(4,2),'PV':(6,2),'DA':(8,2),'VE':(8,4),'GN':(6,2),'FM':(2,2),'DB':(1,1),'DY':(1,1),'DT':(1,1)}
keep={'ST','BN','PH','CU','FW','DO','VS'}
for id,p in plots.items():
 if id in keep or p['kind']in{'reserve','park','outdoor'}:continue
 measured=[]
 for name in p['models']:
  try:measured.append(load(name))
  except FileNotFoundError:pass
 if not measured:
  p['measurement_status']='No canonical FBX for procedural/native landmark; reserved envelope retained, not called verified.';continue
 old=p['rect'][:];ow,od=old[2]-old[0],old[3]-old[1];count,cols=counts.get(id,(1,1));rows=math.ceil(count/cols);w=max(a['dimensions_stud_y_up'][0]for a in measured);dep=max(a['dimensions_stud_y_up'][2]for a in measured);yaw=0
 # Schools and narrow legacy lots use quarter-turn placement to fit their actual long facade.
 if (w+4>ow or dep+26>od) and dep+4<=ow and w+26<=od:w,dep=dep,w;yaw=90
 side=min(12,max(2,(ow-cols*w-(cols-1)*12)/2));front=2;yard=40 if id in{'DS','FM','DB','DY','DT','VF'}else 24
 if id in{'PV','DA','VE'}:yard=32
 wantw=cols*w+(cols-1)*12+2*side;wantd=rows*dep+(rows-1)*24+front+yard
 # Operational yards are sized explicitly for turning/practice, not scaled down to building size.
 if id=='DS':wantw=max(wantw,260);wantd=max(wantd,200)
 if id in{'DB','DY','DT'}:wantw=max(wantw,180);wantd=max(wantd,140)
 if id=='VF':wantw=max(wantw,180);wantd=max(wantd,130)
 if id=='DL':wantw=max(wantw,140);wantd=max(wantd,95)
 if id=='CT':wantw=max(wantw,100);wantd=max(wantd,140)
 wantw=min(ow,math.ceil(wantw*2)/2);wantd=min(od,math.ceil(wantd*2)/2)
 assert w<=wantw and dep<=wantd,(id,w,dep,wantw,wantd)
 # Anchor to the nearest old-parcel edge facing its nearest road; retain every old road envelope.
 cx,cz=(old[0]+old[2])/2,(old[1]+old[3])/2;best=None
 for road in D['roads']:
  for a,b in zip(road['points'],road['points'][1:]):
   if a[1]==b[1]and min(a[0],b[0])<=cx<=max(a[0],b[0]):
    dis=abs(cz-a[1]);candidate=(dis,'north'if a[1]<cz else'south',road['id'],a[1],road['reserve']/2)
   elif a[0]==b[0]and min(a[1],b[1])<=cz<=max(a[1],b[1]):
    dis=abs(cx-a[0]);candidate=(dis,'west'if a[0]<cx else'east',road['id'],a[0],road['reserve']/2)
    candidate=(candidate[0], 'east'if candidate[1]=='seast'else candidate[1],*candidate[2:])
   else:continue
   if best is None or candidate[0]<best[0]:best=candidate
 face=best[1]if best else'north'
 xx=old[0]if face=='west'else old[2]-wantw if face=='east'else round((cx-wantw/2)*2)/2
 zz=old[1]if face=='north'else old[3]-wantd if face=='south'else round((cz-wantd/2)*2)/2
 p.update(rect=[xx,zz,xx+wantw,zz+wantd],v1_envelope=old,measured_models=measured,program={'building_count':count,'columns':cols,'rows':rows,'largest_footprint_stud':[rnd(w),rnd(dep)],'quarter_turn_deg':yaw,'between_houses_stud':12,'rear_yard_stud':yard,'frontage_edge':face,'nearest_road':best[2]if best else None,'yard_or_forecourt':'shared internal yard/parking; unused v1 envelope becomes landscape/infill reserve','note':'Outer future road skeleton retained; local frontage lanes below bring compact parcels to street.'})
 # The first block alone has exact built-road setbacks. Future parcels get short access paths, not invisible assumed roads.
 if best:p['access']={'to_road':best[2],'from':[(xx+(xx+wantw))/2,(zz+(zz+wantd))/2],'needs_frontage_lane':best[0]>max(wantd,wantw)/2+best[4]+4,'native_built':False}
# Re-anchor future parcel markers to resized yards; exact doors outside the first block
# still require a chosen mesh transform, so do not label them measured entrances.
for marker in D['markers']:
 id=marker['plot']
 if id in keep or id not in plots:continue
 parcel=plots[id]
 if 'v1_envelope'not in parcel:continue
 old,new=parcel['v1_envelope'],parcel['rect'];x,y,z=marker['point']
 fx=max(.08,min(.92,(x-old[0])/(old[2]-old[0])));fz=max(.08,min(.92,(z-old[1])/(old[3]-old[1])))
 marker['point']=[rnd(new[0]+fx*(new[2]-new[0])),y,rnd(new[1]+fz*(new[3]-new[1]))]
 marker['layout_status']='v2 parcel-level proposal; align with the final model doorway before Studio placement'
# Typical complete blocks fit real models + courtyard + a surrounding 38-stud street.
typical=[]
for id,title,names,cols,rows,yard in [('center','Центр: фасады бок к боку',['Center_Merchant_Brick','Center_Merchant_Corner'],3,2,26),('residential','Спальный квартал',['panel-9-121','panel-9-box'],2,2,38),('private','Частный сектор',['Night_house_wood_gable','Night_house_brick'],4,2,32)]:
 ms=[load(n)for n in names];w=max(m['dimensions_stud_y_up'][0]for m in ms);dep=max(m['dimensions_stud_y_up'][2]for m in ms)
 gap=2 if id=='center'else 12;width=math.ceil((cols*w+(cols-1)*gap+8+38)/38)*38;depth=math.ceil((2*dep+yard+8+38)/38)*38
 typical.append({'id':id,'title':title,'outer_block_stud':[width,depth],'road_total_width':38,'inner_courtyard_depth':yard,'facade_setback':2,'model_mix':[{'palette':m['palette'],'count':math.ceil(cols*rows/len(ms)),'footprint':[m['dimensions_stud_y_up'][0],m['dimensions_stud_y_up'][2]]}for m in ms],'building_count':cols*rows,'approx_static_triangles':sum(m['triangles']for m in ms)*cols*rows/len(ms),'instruction':'Repeat these compact modules inside macro-districts; add planned inner R2 lanes before buildings. Do not populate every module in the first release.'})
D['typical_blocks']=typical
D['macro_block_fit']=[]
for road in D['roads']:
 if not road['id'].startswith('LU'):continue
 xs=[p[0]for p in road['points']];zs=[p[1]for p in road['points']];w=max(xs)-min(xs)-38;d=max(zs)-min(zs)-38
 D['macro_block_fit'].append({'road_loop':road['id'],'inner_envelope_stud':[w,d],'typical_module_capacity':{t['id']:math.floor(w/t['outer_block_stud'][0])*math.floor(d/t['outer_block_stud'][1])for t in typical},'meaning':'capacity reserve, NOT an order to build all houses; internal streets needed','built_lock':road['id']=='LU1'})
# Exact decoration transforms; keep an 8-stud approach corridor at every entrance.
dec=[]
def decor(name,x,z,yaw=0,group=None):dec.append({'id':f'D{len(dec)+1:03}','palette':name,'position':[x,0,z],'yaw_deg':yaw,'group':group or'plaza','status':'proposed; verify pivots/native collisions'})
for gx in[-1000,-550]:
 for dx,dz in[(-10,-16),(8,0),(-6,18)]:decor('Tree_Birch',gx+dx,-20+dz,0,'tree_island')
 decor('Bush_Round',gx+12,6,0,'tree_island')
for x in[-968,-592]:
 decor('Night_bench_park',x,-55,0);decor('Night_bench_park',x,35,180);decor('Night_soviet_bin',x+10,-55)
for x in[-1254,-1140,-1026,-912,-798,-684,-570,-456]:decor('street_lamp_01',x,124,0,'north_sidewalk')
for x in[-1026,-950,-874,-798,-722,-646,-570,-456]:decor('street_lamp_01',x,178,180,'south_sidewalk')
decor('Night_bus_stop_russian',-1102,118,0,'bus_stop');decor('Night_soviet_bin',-1084,122,0,'bus_stop')
for x in[-985,-933,-881]:decor('Tree_Birch',x,287,0,'rear_courtyard')
for x in[-966,-906]:decor('Night_bench_park',x,269,180,'rear_courtyard')
# Street entrance paths and a rear loading aisle remain free of parked cars.
parking=[{'id':f'P{i+1}','kind':'parking_bay','position':[x,0,310],'yaw_deg':0,'size_stud':[10,18],'purpose':'customer / staff','construction':'own flat markings; do not cut native road slab'}for i,x in enumerate([-1000,-988,-976,-964,-952,-940])]
D['first_block']={'version':2,'reference':'built station / built R2 frame and S0 are immovable','placements':first,'decor':dec,'parking':parking,'spawn':[-760,0,0],'courtyard':{'rect':[-1060,250,-686,330],'pedestrian_strip_z':[250,262],'parking_z':[299,321],'loading_aisle_z':[279,297],'note':'Rear common yard. Keep passage from Lolo three rear moped spaces to west aisle; no box collider around whole buildings.'},'crosswalks':[{'center':[-836,152],'width':8,'across_z':[133,171],'status':'new proposed surface marking, built road position unchanged'}],'track_strip':{'rect':[-1030,-380,-490,-342],'width':38,'proposed_local_track_axis_z':-361,'status':'proposal inside reserved strip; global phase-6 rail axis remains z=-380 and requires transition design; no built track claimed'},'open_reserves':[{'rect':[-1499,-323,-1070,130],'purpose':'landscape / future infill within existing frame'},{'rect':[-680,-130,-325,130],'purpose':'east landscape / future city frontage'}],'studio_placement_tested':False}
# Future compact parcel frontage lanes are proposals. Their geometry is not silently added to built loops.
D['v2_change_log']=['World, Volga, bridge, existing major roads and X1-X5 reserves preserved exactly.','Built station and LU1 fixed; S0 east centre corrected to -190 from owner edge clarification.','Measured parcels use 0.5-stud grid independently of road centre grid 38.','First active row has 2-stud occupied facade/portico setback and shared courtyards.','Other macro-loops remain expansion envelopes; typical smaller modules and access lanes set actual future density.']
D['plots']=[plots.get(p['id'],p)for p in D['plots']]
(ROOT/'docs/city_plan.json').write_text(json.dumps(D,ensure_ascii=False,indent=2)+'\n')
(ROOT/'docs/first_block_layout.json').write_text(json.dumps({'version':2,'meters_per_stud':S,'raw_import_multiplier':1/S,'built_locks':D['built_locks'],**D['first_block']},ensure_ascii=False,indent=2)+'\n')
print('V2',len(D['plots']),'plots;',len(first),'models;',len(dec),'decor')
for a in first:print(a['palette'],a['position'],a['yaw_deg'],a['bounds_world_xz'],'entry',a.get('entry_world'))
