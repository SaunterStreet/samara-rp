"""Blender --background --python scripts/faithful/build.py -- [model names]."""
import hashlib
import json
import math
import re
import sys
import traceback
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import bpy
import numpy as np
from mathutils import Matrix,Vector
from sources import *
from mesh import align, bounds, build_part, chunks, group_arrays
from look import cameras, render
from materials import Library
from signs import transfer,vehicle_marks
from budgets import BASELINE,CLOSED,budget as triangle_budget
from reduction import protected_reduce,retriangulate_tiles
from collision_fit import fit
from tiles import split

def dump(path,data):
    path.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')

def colliders(row):
    if not row['collision']:
        return {'asset':row['asset'],'units':'stud','frame':'Studio model-local','boxes':{},'visualOnly':True}
    c=read(ROOT / row['collision'])
    T=np.array([[-1,0,0],[0,0,1],[0,1,0]])
    parts={}
    for name,d in c.get('colliders',{}).items():
        if isinstance(d,list):d={'bounds_blender_m':d}
        bb=np.array(d['bounds_blender_m']).reshape(2,3)
        p=d.get('center_blender_m',bb.mean(0))
        size=np.abs(T)@np.array(d.get('size_blender_m',bb[1]-bb[0]))/S
        rot=T@np.array(d.get('rotation_blender_3x3',np.eye(3)))@T.T
        parts[name]={'center':(T@p/S).round(6).tolist(),'size':size.round(6).tolist(),'rotation':rot.round(8).ravel().tolist(),
                     'canCollide':d.get('can_collide',True),'canQuery':d.get('can_query',True)}
    return {'asset':row['asset'],'units':'stud','frame':'Studio model-local (-x,z,y)/0.28; facade +Z','boxes':parts}

def make(row,record):
    name=row['asset'];folder=WORK/'candidates'/name;folder.mkdir(parents=True,exist_ok=True)
    scan={'In_Soldier_Monument','In_Star_Memorial','In_Old_Soviet_Apartment_Building','In_Electrical_Substation_Drone_Scan'}
    prior=row['metadata'].get('source_audit',{}).get('triangles_selected_source')
    budget=triangle_budget(name,row['category'])
    previous=BASELINE[name][-1];revised=previous!='В поставке'
    record.update(original=prior,budget=budget)
    if name in CLOSED:raise ValueError('Окончательно отклонено владельцем: '+('3 млн треугольников' if name=='In_Merchant_Neo_4' else 'скан / расплавленная форма'))
    if name in scan:raise ValueError('Фотограмметрия исходника')
    if prior and prior>budget*2.5 and name!='In_Tires_Decor':raise ValueError('Требуется сократить %.1f%% при допустимых 60%%'%(100*(1-budget/prior)))
    obs,path=load(row);record['source']=str(path.relative_to(ROOT))
    spread,yaw,delta=align(obs,row);record.update(axisScaleSpread=round(spread,4),yaw=yaw,boundsErrorStud=round(float(delta),4))
    lib=Library(path,folder,name)
    materials=list(dict.fromkeys(m for o in obs for m in o.data.materials))
    # Discard unused material slots, important for native architecture recipes.
    active={o.data.materials[p.material_index] for o in obs for p in o.data.polygons if o.data.materials}
    prepared={m:lib.material(m,i) for i,m in enumerate(m for m in materials if m in active)}
    if any(not o.data.materials for o in obs):prepared[None]=lib.material(None,len(prepared))
    record['original']=sum(len(p.vertices)-2 for o in obs for p in o.data.polygons)
    if record['original']>budget*2.5 and name!='In_Tires_Decor':raise ValueError('Требуется сократить %.1f%% при допустимых 60%%'%(100*(1-budget/record['original'])))
    c=read(ROOT/row['collision']) if row['collision'] else {};cams=cameras(obs,c.get('entry'))
    render(cams,folder,'original')
    extra_tiles=name in ('In_Russian_Panel_House','In_Soviet_Electrical_Substation_Old')
    if record['original']>budget:protected_reduce(obs,round(budget*.85) if extra_tiles else budget)
    role_bounds={}
    if name.startswith('GasStation_'):
        for o in obs:
            if o.name.startswith(('Shell_Canopy','Shell_Column','Shell_Pylon','Shell_Shop','Details_Pump')) and not any(s in o.name for s in ('Brand','Fuel','Board')):
                role_bounds[o.name]=bounds([o])
    art=transfer(row,obs)+vehicle_marks(name,cams[1],folder)
    if name.startswith('Night_metal_garage') or name=='Volzhanka_3110':
        for m,(dest,spec) in prepared.items():
            if not m:continue
            colors={'MetalSheetDark':(.12,.16,.16),'MetalSheetLight':(.35,.51,.39) if name.endswith('Sage') else (.66,.52,.32) if name.endswith('Sand') else (.42,.48,.49),'WhiteWood':(.58,.57,.50),'BodyColor':(.15,.19,.24),'WheelBody':(.17,.20,.22)}
            if m.name not in colors:continue
            rgb=colors[m.name];dest.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(*rgb,1)
            spec['color']=[round(255*(1.055*c**(1/2.4)-.055)) for c in rgb]

    for o in art:
        m=o.data.materials[0];prepared[m]=lib.material(m,len(prepared))
    obs.extend(art)
    groups=group_arrays(obs,lib.uv)
    for m,transform in lib.transforms.items():
        if m not in groups:continue
        # glTF texture coordinates use a top-left origin. Preserve the
        # authored sampler's UVs when flattening its transform into the FBX.
        uv=groups[m][:,:,6:8].copy();uv[:,:,1]=1-uv[:,:,1]
        angle=transform.get('rotation',0);c,s=math.cos(angle),math.sin(angle)
        uv=(uv*np.array(transform.get('scale',[1,1])))@np.array([[c,s],[-s,c]])+transform.get('offset',[0,0])
        uv[:,:,1]=1-uv[:,:,1];groups[m][:,:,6:8]=uv
    if name.endswith(('_Sand','_Sage')) and not name.startswith('Night_school'):
        for m,data in list(groups.items()):
            info=lib.original.get(m.name,{}) if m else {}
            ref=info.get('pbrMetallicRoughness',{}).get('baseColorTexture') or info.get('extensions',{}).get('KHR_materials_pbrSpecularGlossiness',{}).get('diffuseTexture')
            if not ref:continue
            idx=lib.doc['textures'][ref['index']]['source']
            tex=ROOT/'assets/sources/buildings'/name/'textures'/('Facade_Image_%d.png'%idx)
            if not tex.exists():continue
            idxs=(np.abs(data[:,:,5].mean(1))<.25)&(data[:,:,2].mean(1)>.4)
            if not np.any(idxs):continue
            tinted=prepared[m][0].copy();tinted.name='Facade_'+m.name
            spec=dict(prepared[m][1]);spec['colorMap']=lib.map(tex.read_bytes(),'facade',[1]*4,1024)
            shader=tinted.node_tree.nodes.get('Principled BSDF')
            shader.inputs['Base Color'].links[0].from_node.image=bpy.data.images.load(str(folder/spec['colorMap']))
            groups[tinted]=data[idxs];groups[m]=data[~idxs];prepared[tinted]=(tinted,spec)

    for m, data in list(groups.items()):
        if name=='In_Old_Mint' and m.name=='Material.004':
            # Two intersecting roof strips in the unlit source occupy exactly the
            # same plane. Give the narrow cap a 1mm height above the wider cap.
            xyz=data[:,:,:3]
            strip=(np.max(abs(xyz[:,:,2]-10.36824),axis=1)<.001)&(np.max(abs(xyz[:,:,0]),axis=1)<1.48)
            data[strip,:,2]+=.001
            # The cap has its own vertices so the normal/UV of the base stays intact.
            data[strip,:,8]+=1_000_000
        edges=np.diff(data[:,:,:3].astype('d'),axis=1)
        groups[m]=data[np.linalg.norm(np.cross(edges[:,0],edges[:,1]),axis=1)>1e-12]
        if not len(groups[m]):del groups[m]
    collision=fit(name,groups,role_bounds) if revised and row['category']!='transport' else colliders(row)
    tile_detail=revised and ('Крупный план' in previous or 'после уменьшения' in previous or name=='In_Soviet_Gate' or extra_tiles)
    if tile_detail:
        tiled=0
        for m,tris in list(groups.items()):
            material,spec=prepared[m];grid=lib.tile_grid(spec)
            if grid==(1,1):continue
            del groups[m]
            for key,cut in split(tris,grid):
                new,info=lib.tile_material(material,spec,key,grid)
                groups[new]=cut;prepared[new]=(new,info);tiled+=1
            lib.full_images.clear()
        record['tileMaterials']=tiled
    for obj in obs:bpy.data.objects.remove(obj,do_unlink=True)
    total=sum(len(t) for t in groups.values());record['output']=total
    if total>budget and record.get('tileMaterials'):
        groups=retriangulate_tiles(groups,prepared)
        total=sum(len(t) for t in groups.values());record['output']=total
    if total>budget:raise ValueError(f'После защиты UV и силуэта {total:,} tri при лимите {budget:,}')
    specs={};parts=[]
    for i,(mat,tris) in enumerate(groups.items()):
        m,spec=prepared[mat]
        for j,data in enumerate(chunks(tris)):
            label='F_%02d_%02d'%(i,j)
            o=build_part(label,data,m);specs[label]=spec;parts.append(o)
    record.update(parts=len(parts),textures=len(list(folder.glob(name+'__*.png'))),issues=lib.issues)
    surface_area=sum(sum(p.area for p in o.data.polygons) for o in parts)
    fbx=folder/(name+'.fbx')
    bpy.ops.object.select_all(action='DESELECT')
    root=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(root);root.select_set(True)
    for o in parts:o.parent=root;o.select_set(True)
    bpy.ops.export_scene.fbx(filepath=str(fbx),use_selection=True,object_types={'EMPTY','MESH'},global_scale=1,
        apply_scale_options='FBX_SCALE_UNITS',axis_forward='-Z',axis_up='Y',bake_anim=False,use_triangles=True,path_mode='RELATIVE',embed_textures=False)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(fbx),use_image_search=False)
    actual=[o for o in bpy.context.scene.objects if o.type=='MESH']
    assert {o.name for o in actual}==set(specs) and all(len(o.data.polygons)<=10000 and len(o.data.materials)==1 for o in actual)
    roundtrip=sum(len(o.data.polygons) for o in actual)
    if roundtrip!=total:
        surface_after=sum(sum(p.area for p in o.data.polygons) for o in actual)
        record['fbxAreaBefore']=round(surface_area,5);record['fbxAreaAfter']=round(surface_after,5)
        if not (0<=total-roundtrip<=max(2,round(total*.001)) and abs(surface_after-surface_area)<=surface_area*.0001):
            render(cams,folder,'trial')
            raise ValueError(f'На повторном импорте {total-roundtrip} исчезнувших треугольников. Площадь поверхностей {surface_area:.2f} → {surface_after:.2f} м²')
        record['discardedSlivers']=total-roundtrip;record['roundtripTriangles']=roundtrip
    for o in actual:
        sp=specs[o.name]
        if sp.get('colorMap'):
            assert any(n.type=='TEX_IMAGE' and n.image and Path(bpy.path.abspath(n.image.filepath)).resolve()==folder/sp['colorMap'] for n in o.data.materials[0].node_tree.nodes)
    render(cams,folder,'result')
    dump(folder/(name+'.roblox-materials.json'),specs);dump(folder/(name+'.collision.json'),collision)
    record['maxPart']=max(len(o.data.polygons) for o in actual)
    record['newCollision']=collision.get('source')=='final geometry'

def main():
    targets=set(sys.argv[sys.argv.index('--')+1:]) if '--' in sys.argv else set()
    (WORK/'records').mkdir(parents=True,exist_ok=True)
    for row in sorted(scope(),key=lambda r:(not bool(r['config']),r['batch']!='20_incoming_a',r['asset'])):
        n=row['asset'];dest=WORK/'records'/(n+'.json')
        if targets and n not in targets or not targets and dest.exists():continue
        record={'asset':n}
        try:make(row,record)
        except Exception as exc:
            record['reason']=str(exc) or type(exc).__name__;traceback.print_exc()
        dump(dest,record);print('FAITHFUL',n,record,flush=True)
if __name__=='__main__':main()
