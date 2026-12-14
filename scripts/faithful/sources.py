"""Resolve immutable downloads or the project's original authoring geometry."""
import ast
import importlib.util
import json
import re
import sys
import zipfile
from pathlib import Path

import bpy
from mathutils import Matrix

ROOT = Path(__file__).resolve().parents[2]
LIB = ROOT / 'assets/sources'
PIPE = LIB / '_pipeline'
QA = PIPE / 'preimport-qa'
WORK = ROOT / '.research/faithful'
DL = LIB / '_downloads'
S = .28


def read(path):
    return json.loads(path.read_text())


def load_module(path):
    spec = importlib.util.spec_from_file_location(path.stem, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def scope():
    rows = read(QA / 'catalog.json')
    selected = [r for r in rows if (ROOT / r['fbx']).is_file() and (
        r['batch'] in ('13_v3_visual', '20_incoming_a') or
        r['category'] in ('shops', 'industrial', 'transport', 'civic') or
        any(w in r['asset'] for w in ('Bench', 'Bus_Stop', 'Gate', 'Bridge', 'Lamp_Post', 'Environment_', 'Concrete_Block', 'Trash_Container', 'Tires_Decor'))
    ) and r['category'] != 'interior']
    for r in selected:
        path=(ROOT/r['fbx']).with_suffix('.collision.json')
        if path.exists():r['collision']=str(path.relative_to(ROOT))
    names={r['asset'] for r in selected}
    for file in sorted((LIB/'vehicles').glob('*/prepared.json')):
        n=file.parent.name
        if not n[0].isupper() or n in names:continue
        d=read(file)
        if not d.get('dimensions_m'):continue
        selected.append({'asset':n,'category':'transport','legacy':True,'batch':'vehicles','config':{},
                         'dimensions':d['dimensions_m'],'collision':None,'metadata':{'source_audit':{'triangles_selected_source':d.get('source_triangles')}}})
    return selected


def archive_scene(archive):
    folder = WORK / 'originals' / archive.stem
    scene = folder / 'scene.gltf'
    if not scene.exists():
        with zipfile.ZipFile(archive) as z:
            assert all(not Path(n).is_absolute() and '..' not in Path(n).parts for n in z.namelist())
            z.extractall(folder)
    return scene


def original_center(name):
    # Evaluate the original shape recipe. Substitute read-only materials and
    # return geometry before its historical partition/decimation/export pass.
    path = PIPE / 'city-center/build_originals.py'
    tree = ast.parse(path.read_text())
    defs = [s for s in tree.body if not isinstance(s, ast.For)]
    env = {'__file__': str(path)}
    exec(compile(ast.Module(defs, []), str(path), 'exec'), env)
    folder = LIB / 'buildings' / name

    def texture(key, path):
        if not path.exists():
            kind='red_brick_03' if 'brick' in key.lower() else 'white_plaster_02'
            path=next((LIB/'materials'/kind/'textures').glob('*diff*.png'))
        m = env['mat'](key, (1, 1, 1))
        node = m.node_tree.nodes.new('ShaderNodeTexImage')
        node.image = bpy.data.images.load(str(path), check_existing=True)
        m.node_tree.links.new(node.outputs['Color'], m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
        return m

    def sign(label, x, y, z, w, h=.55, color=None):
        signs = read(PIPE / 'city-center/signs/manifest.json')
        brand={'ГОРОДСКОЙ БАНК':'sbor','МАСТЕРСКАЯ':'svyazist','ТОРГОВЫЙ ЦЕНТР':'civic_mall','ГОРОДСКАЯ БОЛЬНИЦА':'civic_hospital','ПРИЁМНОЕ ОТДЕЛЕНИЕ':'civic_reception','ГОРОДСКАЯ ПОЛИЦИЯ':'civic_police','ГОРОДСКОЙ РЫНОК':'civic_market','СТОЛОВАЯ · КАФЕ':'civic_cafe','ПРОДУКТЫ':'civic_groceries'}.get(label)
        art=ROOT/'assets/branding/polish'/(str(brand)+'_sign_face.png')
        mat=texture('Sign_'+str(len(env['SIGNS'])),art if art.exists() else PIPE/'city-center/signs'/signs[label])
        env['SIGNS'].append(label)
        y -= .345
        env['G']['Details'].poly([(x-w/2,y,z-h/2),(x+w/2,y,z-h/2),(x+w/2,y,z+h/2),(x-w/2,y,z+h/2)], mat, [(0,0),(1,0),(1,1),(0,1)])

    env.update(only={name}, texmat=lambda key, asset, *args: texture(key, folder/'textures'/(key+'.png')),
               sign=sign, complete=lambda *args: [g.create(k) for k,g in env['G'].items()])
    exec(compile(ast.Module([tree.body[-1]], []), str(path), 'exec'), env)
    return path


def project_source(n, folder, meta):
    source = meta.get('source','')
    if n.startswith('GasStation_'):
        path=PIPE/'build_gas_variants.py'
        archive=archive_scene(DL/'a_gas_station.zip')
        normalize=(PIPE/'inspect_downloads.py').read_text().split(' bpy.ops.wm.read_factory_settings',1)[1].split(' info=',1)[0]
        normalize='def center():\n bpy.ops.wm.read_factory_settings'+normalize
        env={'bpy':bpy,'Matrix':Matrix,'Vector':__import__('mathutils').Vector,'math':__import__('math'),'VEHICLES':{},'stem':'a_gas_station','src':archive,'m':load_module(PIPE/'prepare_blender.py')}
        exec(normalize+'\ncenter()',env)
        program=path.read_text().split(' # Global combined')[0]
        program=program.replace(" name='GasStation_'+network;", " if network!=chosen:continue\n name='GasStation_'+network;")
        program='\n'.join(l for l in program.splitlines() if not l.startswith(' bpy.ops.wm.open_mainfile'))
        import re
        program=re.sub(r'mods.append\(\{[^\n]*?m.reduce\(o,\d+\)\}\)', 'pass', program)
        program=program[:program.index(' import shutil')]+program[program.index(' signage=textured'):]
        exec(compile(program,str(path),'exec'),{'__file__':str(path),'chosen':n.split('_')[-1]})
        return path
    if n == 'Factory_Workshop':
        path=PIPE/'city-expansion/build_workshop.py'
        geometry=path.read_text().split('textures=p.images_to_png')[0]
        geometry=geometry.replace("if role=='Details':reductions.append(m.reduce(o,450))","")
        exec(compile(geometry,str(path),'exec'),{'__file__':str(path)})
        return path
    if n == 'Vokzal_Samara':
        return folder / 'Vokzal_Samara_source.blend'
    if source.endswith('architecture.py') and not n.startswith(('panel-', 'khrushchevka')):
        a = load_module(PIPE / 'art-v3/architecture.py')
        recipe = a.merchant if n.startswith('Center_') else a.depot if n.startswith('Depot_') else a.showroom if n=='car-showroom' else a.civic
        builder=recipe(n)
        builder.finish()
        for sign in builder.signs:
            art=folder/'textures'/('polish_V3_Sign_'+sign['part']+'.png')
            if not art.exists():continue
            image=bpy.data.images.load(str(art))
            material=bpy.data.materials.new('Sign_'+sign['part']);material.use_nodes=True
            shader=material.node_tree.nodes.get('Principled BSDF')
            tex=material.node_tree.nodes.new('ShaderNodeTexImage');tex.image=image
            material.node_tree.links.new(tex.outputs['Color'],shader.inputs['Base Color'])
            x,y,z=sign['center_stud'];w,h=sign['size_stud'];y-=.071
            points=[((x+u*w)*S,y*S,(z+v*h)*S) for u,v in [(-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)]]
            me=bpy.data.meshes.new('Face');me.from_pydata(points,[],[(0,1,2,3)]);me.update()
            uv=me.uv_layers.new()
            for loop,co in zip(uv.uv,[(0,0),(1,0),(1,1),(0,1)]):loop.vector=co
            o=bpy.data.objects.new('Lettering_'+sign['part'],me);bpy.context.collection.objects.link(o);me.materials.append(material)
        return PIPE / 'art-v3/architecture.py'
    if source.endswith('build_originals.py'):
        return original_center(n)
    if n == 'DudoPizza' or n == 'Dudo_Courier_Moped':
        path = PIPE / ('art-v3/dudo.py' if n=='DudoPizza' else 'art-v3/liveries.py')
        # Only the original visual authoring statements. The old postprocess
        # writes FBX/atlases and imports collision donors; neither is needed.
        program = path.read_text()
        if n=='DudoPizza':
            code = program[:program.index('def main():')] + 'def author():\n' + program[program.index(' mats={};visual=[]'):program.index(' colmat=')]
            code = code.replace("dst=F/'textures'/file;shutil.copy2(ART/file,dst);","dst=F/'textures'/('polish_'+name+'.png');dst=dst if dst.exists() else ART/file;")
        else:
            code = program[:program.index('def artwork')] + 'def author():\n' + program[program.index(' bpy.ops.wm.read_factory_settings',program.index('def moped')):program.index(' for o in obs:bake_diffuse')]
        if n=='Dudo_Courier_Moped':
            code += program[program.index(" mat=artwork(f,'Dudo_Cargo_Sign'"):program.index(' data=',program.index(" mat=artwork(f,'Dudo_Cargo_Sign'"))]
        env={'__file__':str(path),'f':folder,'artwork':lambda f,key,file: sys.modules['common'].texture(key,ROOT/'assets/branding/v3'/file)}
        exec(compile(code,str(path),'exec'),env)
        env['author']()
        return path
    if meta.get('source_slug'):
        slug = meta['source_slug']
        path = DL / slug / 'original.glb'
        if not path.exists(): path = DL / ('center-'+slug) / 'original.glb'
        if path.exists(): return path
    audit = read(PIPE / 'downloaded-audit.json')
    if n == 'Dudo_Courier_Car': return archive_scene(DL/'lada_2107_low_poly.zip')
    if meta.get('download_name') and (DL/(meta['download_name']+'.zip')).exists():
        return archive_scene(DL/(meta['download_name']+'.zip'))
    for a in audit:
        if source and a.get('source')==source:
            return archive_scene(DL / a['archive'])
    return next((p for p in (folder/'original').glob('*') if p.suffix.lower() in ('.blend','.glb','.gltf')), None)


def load(row):
    n = row['asset']
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if row['config']:
        c=row['config']
        path=ROOT / c['source']
    else:
        folder = next(LIB.glob('*/'+n+'/prepared.json')).parent
        path = project_source(n,folder,read(folder/'prepared.json'))
    if path is None or not path.exists():
        raise ValueError('Не найден авторский меш для этой версии')
    if path.suffix=='.blend':
        bpy.ops.wm.open_mainfile(filepath=str(path),load_ui=False,use_scripts=False)
        for im in bpy.data.images:
            if im.source=='FILE' and not im.packed_file and not Path(bpy.path.abspath(im.filepath)).is_file():
                match=list((path.parent/'textures').glob(Path(im.filepath).name))
                if match: im.filepath=str(match[0]); im.reload()
    elif path.suffix in ('.gltf','.glb'):
        bpy.ops.import_scene.gltf(filepath=str(path))
    bpy.context.view_layer.update()
    selected = set(row['config'].get('select',[]))
    obs=[o for o in bpy.context.scene.objects if o.type=='MESH' and not o.name.startswith('COL_') and not o.hide_render and (not selected or o.name in selected)]
    if n.startswith(('panel-','khrushchevka')) or n in ('stalinka','brick-yard-garage','supermarket'):
        obs=[o for o in obs if not re.search(r'ceiling_lamp|ground|\bnull\b',o.name+' '+' '.join(m.name for m in o.data.materials if m),re.I)]
    if n=='BMV_36':obs=[o for o in obs if all(m.name!='Scene' for m in o.data.materials if m)]
    worlds={o:o.matrix_world.copy() for o in obs}
    for o in list(bpy.context.scene.objects):
        if o not in worlds: bpy.data.objects.remove(o,do_unlink=True)
    for o in obs:
        o.parent=None
        o.matrix_world=worlds[o]
    bpy.context.view_layer.update()
    if n=='khrushchevka-5':
        import numpy as np
        from mesh import bounds
        boxes=np.array([bounds([o]) for o in obs]);centers=boxes.mean(1)
        lo,hi=np.quantile(centers,[.005,.995],axis=0);span=np.maximum(hi-lo,.001)
        for o,b in zip(obs.copy(),boxes):
            if any(b[0,i]>hi[i]+span[i]*.35 or b[1,i]<lo[i]-span[i]*.35 for i in (0,1)):
                obs.remove(o);bpy.data.objects.remove(o,do_unlink=True)
    if n=='In_Panel_Construction_Kit':
        import bmesh
        from mesh import coordinates
        import numpy as np
        world=np.concatenate([coordinates(o) for o in obs])
        high=world[world[:,2]>world[:,2].min()+.45*np.ptp(world[:,2])]
        lo=high[:,:2].min(0)-.005*np.ptp(world[:,:2],axis=0)
        hi=high[:,:2].max(0)+.005*np.ptp(world[:,:2],axis=0)
        for o in obs.copy():
            bm=bmesh.new();bm.from_mesh(o.data)
            outside=[v for v in bm.verts if any(not lo[i]<=(o.matrix_world@v.co)[i]<=hi[i] for i in (0,1))]
            bmesh.ops.delete(bm,geom=outside,context='VERTS')
            bm.to_mesh(o.data);bm.free()
            if not len(o.data.polygons):
                obs.remove(o);bpy.data.objects.remove(o,do_unlink=True)
    return obs, path
