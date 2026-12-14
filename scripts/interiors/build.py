"""Run with Blender -b -P scripts/interiors/build.py. No publishing or asset IDs."""
import json,math,sys
from pathlib import Path
from collections import defaultdict
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE));sys.path.insert(0,str(HERE.parent/'faithful'))
import bpy
import numpy as np
from mathutils import Vector
from materials import Image
from mesh import build_part,chunks
from finishes import ROOT,DEST,create_finishes,rgb,sign,texture
from layout import ROOMS
from native import write

S=.28
def world(p):return Vector((-p[0]*S,p[2]*S,p[1]*S))
def dump(p,d):p.write_text(json.dumps(d,indent=2,ensure_ascii=False)+'\n')

def faces(d):
    size=np.asarray(d['size']);a=math.radians(d['yaw']);c,s=math.cos(a),math.sin(a)
    rot=np.array(((c,0,s),(0,1,0),(-s,0,c)))
    def face(local,uv):
        xyz=np.array([world(v@rot.T+d['pos']) for v in local])
        for i in range(1,len(xyz)-1):
            sel=[0,i,i+1];p=xyz[sel];n=np.cross(p[1]-p[0],p[2]-p[0]);n/=np.linalg.norm(n)
            yield [list(pos)+n.tolist()+list(uv[k])+[0] for k,pos in zip(sel,p)]
    if d['shape']=='Cylinder':
        for k in range(16):
            a,b=2*math.pi*k/16,2*math.pi*(k+1)/16
            low=lambda a,x: np.array((x,math.cos(a)/2,math.sin(a)/2))*size
            vs=[low(a,-.5),low(b,-.5),low(b,.5),low(a,.5)]
            yield from face(vs,[(0,0),(1,0),(1,1),(0,1)])
            for side in (-.5,.5):
                co=[np.array((side*size[0],0,0)),low(a,side),low(b,side)]
                yield from face(co if side>0 else co[::-1],[(.5,.5),(1,0),(0,1)])
        return
    for axis in range(3):
        u,v=(axis+1)%3,(axis+2)%3
        for side in (-1,1):
            coords=[];uv=[]
            for du,dv in [(-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)]:
                off=np.zeros(3);off[axis]=side*.5;off[u]=du;off[v]=dv;coords.append(off*size)
                if isinstance(d['mat'],tuple):uv.append([du+.5,dv+.5])
                else:uv.append([(du+.5)*size[u]/4,(dv+.5)*size[v]/4])
            if side<0:coords.reverse();uv.reverse()
            yield from face(coords,uv)

def materials(room):
    cache={}
    for p in room.pieces:
        key=p['mat']
        if key in cache:continue
        is_sign=isinstance(key,tuple)
        mat=bpy.data.materials.new('Sign_'+key[1] if is_sign else key);mat.use_nodes=True
        shader=mat.node_tree.nodes.get('Principled BSDF')
        file=sign(room.id,key,p['size']) if is_sign else texture(key) if key in ('terrazzo','oak','plaster','tile','card') else None
        color=[255]*3 if file else list(rgb(key))
        linear=[((v/255+.055)/1.055)**2.4 if v>10 else v/255/12.92 for v in color]
        shader.inputs['Base Color'].default_value=(*linear,1)
        shader.inputs['Roughness'].default_value=.36 if key in ('metal','glass') else .68
        alpha=.72 if key=='glass' else 1
        shader.inputs['Alpha'].default_value=alpha
        if key=='light':
            shader.inputs['Emission Color'].default_value=(*linear,1);shader.inputs['Emission Strength'].default_value=1.8
        spec={'source_material':mat.name,'alpha':False,'color':color,'transparency':round(1-alpha,2),'doubleSided':True}
        if file:
            node=mat.node_tree.nodes.new('ShaderNodeTexImage');node.image=bpy.data.images.load(str(DEST/file),check_existing=True)
            mat.node_tree.links.new(node.outputs['Color'],shader.inputs['Base Color']);spec['colorMap']=file
        cache[key]=(mat,spec)
    return cache

def assemble(pieces,cache):
    groups=defaultdict(list)
    for d in pieces:groups[d['mat']].extend(faces(d))
    specs={};parts=[]
    for i,(key,rows) in enumerate(groups.items()):
        m,spec=cache[key];data=np.asarray(rows,dtype='f');data[:,:,8]=np.arange(len(data)*3).reshape(-1,3)
        for j,sub in enumerate(chunks(data)):
            n=f'Room_{i:02}_{j:02}';parts.append(build_part(n,sub,m));specs[n]=spec
    return parts,specs

def mannequin(room):
    # Fifteen R15 segments, overall height 5.5 studs; preview only.
    x,z={'Station':(9,-4.5),'Bank':(5,-5),'PhoneShop':(-3,-4.8),'Pizzeria':(8,-3.7),'Dormitory':(13,-5),'Workshop':(-13,-4)}[room.id]
    blocks=[('Head',(0,4.98,0),(1.02,1.04,.96),'cream'),('UpperTorso',(0,3.94,0),(1.45,1.03,.78),'blue'),('LowerTorso',(0,3.10,0),(1.21,.68,.72),'blue')]
    for side in (-1,1):
        for name,y,width,height,off,m in [('UpperArm',4.03,.42,.90,.95,'blue'),('LowerArm',3.24,.40,.68,.95,'blue'),('Hand',2.72,.39,.38,.95,'cream'),('UpperLeg',2.22,.53,1.09,.35,'navy'),('LowerLeg',1.13,.48,1.05,.35,'navy'),('Foot',.33,.53,.66,.35,'metal')]:
            blocks.append((name,(off*side,y,.02),(width,height,.66),m))
    return [dict(key=n,pos=(x+px,py,z+pz),size=s,mat=m,shape='Block',yaw=-12,solid=False) for n,(px,py,pz),s,m in blocks]

def preview(room,cut):
    sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.samples=12;sc.cycles.use_denoising=True
    sc.world=bpy.data.worlds.new('Overcast');sc.world.use_nodes=True
    bg=sc.world.node_tree.nodes.get('Background');bg.inputs[0].default_value=(.60,.71,.79,1);bg.inputs[1].default_value=.6
    def light(label,p,power,dim):
        a=bpy.data.lights.new(label,'AREA');a.energy=power;a.shape='DISK';a.size=dim
        o=bpy.data.objects.new(label,a);sc.collection.objects.link(o);o.location=world(p)
    for x in (-room.w*.24,room.w*.24):
        for z in (-room.d*.25,room.d*.25):light('Ceiling lamp',(x,room.h-.65,z),75,3)
    cam=bpy.data.cameras.new('View');obj=bpy.data.objects.new('View',cam);sc.collection.objects.link(obj);sc.camera=obj
    p,t=(((room.w*.79,room.h*2.55,room.d*.91),(0,room.h*.20,0)) if cut else room.eye)
    cam.type='ORTHO' if cut else 'PERSP';cam.ortho_scale=max(room.w,room.d)*S*1.43;cam.lens=23
    obj.location=world(p);obj.rotation_euler=(world(t)-obj.location).to_track_quat('-Z','Y').to_euler()
    sc.render.resolution_x=960;sc.render.resolution_y=620;sc.render.resolution_percentage=100
    sc.render.image_settings.file_format='PNG';sc.view_settings.view_transform='AgX'
    out=ROOT/'docs/images/interiors';out.mkdir(parents=True,exist_ok=True)
    sc.render.filepath=str(out/(room.id+('-wide.png' if cut else '-eye.png')));bpy.ops.render.render(write_still=True)

def author_scene(room):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    cache=materials(room)
    for d in room.pieces:
        parts,_=assemble([d],cache)
        parts[0].name=d['key'];parts[0]['collision_box']=d['solid']
    for key,value in room.markers.items():
        empty=bpy.data.objects.new(key,None);bpy.context.collection.objects.link(empty)
        empty.location=world(value['position']);empty.empty_display_type='ARROWS';empty.empty_display_size=.36
    bpy.context.scene.unit_settings.system='METRIC'
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.file.pack_all()
    sources=ROOT/'assets/interiors/sources';sources.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(sources/(room.id+'.blend')),compress=True,check_existing=False)

def main():
    global DEST
    import finishes
    sys.path.insert(0,str(ROOT/'scripts/moderation'))
    from gate import staging,promote
    delivery=DEST
    finishes.DEST=DEST=staging(delivery)
    create_finishes();write();rows={}
    for room in ROOMS.values():
        author_scene(room)
        bpy.ops.wm.read_factory_settings(use_empty=True);cache=materials(room)
        parts,specs=assemble(room.pieces,cache)
        fbx=DEST/(room.id+'.fbx');root=bpy.data.objects.new(room.id,None);bpy.context.collection.objects.link(root)
        for obj in parts:obj.parent=root
        bpy.ops.export_scene.fbx(filepath=str(fbx),object_types={'EMPTY','MESH'},axis_forward='-Z',axis_up='Y',bake_anim=False,use_triangles=True,path_mode='RELATIVE',apply_scale_options='FBX_SCALE_UNITS')
        boxes={}
        for i,d in enumerate(room.pieces):
            if d['solid']:
                a=math.radians(d['yaw']);c,s=math.cos(a),math.sin(a)
                boxes[f"{d['key']}_{i}"]={'center':d['pos'],'size':d['size'],'rotation':[c,0,s,0,1,0,-s,0,c],'canQuery':True,'canCollide':True}
        dump(DEST/(room.id+'.collision.json'),{'asset':room.id,'frame':'Studio model-local','units':'stud','boxes':boxes})
        dump(DEST/(room.id+'.roblox-materials.json'),specs);dump(DEST/(room.id+'.markers.json'),room.markers)
        bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.fbx(filepath=str(fbx),use_image_search=False)
        imported=[o for o in bpy.context.scene.objects if o.type=='MESH'];tris=sum(len(o.data.polygons) for o in imported)
        assert set(specs)=={o.name for o in imported} and tris<=40000
        assert all(len(o.data.materials)==1 and len(o.data.polygons)<=10000 for o in imported)
        assert max(max(abs(v.vector[0]) for v in o.data.uv_layers.active.uv) for o in imported)>1
        rows[room.id]={'triangles':tris,'parts':len(imported),'boxes':len(boxes),'markers':sorted(room.markers)}
        for cut in (True,False):
            bpy.ops.wm.read_factory_settings(use_empty=True);cache=materials(room)
            pieces=[d for d in room.pieces if not cut or (d['key'] not in ('Ceiling','FrontWall','LightHousing','WarmLight') and not (d['pos'][2]>room.d/2-1 or d['pos'][0]>room.w/2-1))]
            assemble(pieces+mannequin(room),cache);preview(room,cut)
        print('INTERIOR',room.id,rows[room.id],flush=True)
    dump(DEST/'manifest.json',rows)
    promote(DEST,delivery)
if __name__=='__main__':main()
