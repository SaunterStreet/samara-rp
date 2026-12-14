"""Render eye-level review frames from the native layout, using Blender in background.

Blender -b -t 3 -P scripts/interiors/preview_quarter.py
Only review files in build/city_v3/interior-views are written.
"""
import math
import sys
from pathlib import Path
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from finishes import ROOT, rgb
from quarter import SWATCHES, district_rooms
from viewpoints import CAMERAS

ROOMS = district_rooms()
OUT = ROOT / 'build/city_v3/interior-views'
OUT.mkdir(exist_ok=True, parents=True)

def pos(p):
    return Vector((p[0],-p[2],p[1]))

def colour(key):
    values = bytes.fromhex(SWATCHES[key][0]) if key in SWATCHES else rgb(key)
    return tuple((v/255)**2.2 for v in values)+(1,)

def material(key):
    mat=bpy.data.materials.get(key)
    if mat:return mat
    mat=bpy.data.materials.new(key);mat.diffuse_color=colour(key)
    mat.use_nodes=True
    bsdf=mat.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value=colour(key)
    if key in ('opal','paper','day','haze','mist'):
        bsdf.inputs['Emission Color'].default_value=colour(key)
        bsdf.inputs['Emission Strength'].default_value=1.5 if key in ('opal','paper') else .5
    if key=='glass':
        bsdf.inputs['Transmission Weight'].default_value=.82
        bsdf.inputs['Roughness'].default_value=.16
    return mat

def render(room):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.render.engine='CYCLES';scene.cycles.samples=9;scene.cycles.use_denoising=True
    scene.render.threads_mode='FIXED';scene.render.threads=3
    scene.render.resolution_percentage=100
    scene.render.resolution_x,scene.render.resolution_y=600,338
    world=bpy.data.worlds.new('Ambient');scene.world=world
    world.use_nodes=True;world.node_tree.nodes.get('Background').inputs['Color'].default_value=(.65,.72,.8,1)
    world.node_tree.nodes.get('Background').inputs['Strength'].default_value=.65
    font=bpy.data.fonts.load(str(next((ROOT/'assets/sources/fonts/rubik').glob('*.ttf'))))
    def light(name,xyz,power,tint,area):
        l=bpy.data.lights.new(name,'AREA');l.energy=power;l.color=tint;l.shape='DISK';l.size=area
        o=bpy.data.objects.new(name,l);scene.collection.objects.link(o);o.location=pos(xyz)
        return o
    vertices=[];faces=[];materials=[];indices=[]
    for piece in room.pieces:
        if piece.get('invisible'):continue
        x,y,z=piece['pos'];w,h,d=piece['size'];a=math.radians(piece['yaw'])
        sign=isinstance(piece['mat'],tuple);mat=piece['mat'][3] if sign else piece['mat']
        if mat not in materials:materials.append(mat)
        idx=len(vertices)
        for dx,dy,dz in ((-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)):
            lx=dx*w/2;lz=dz*d/2
            vertices.append(pos((x+math.cos(a)*lx+math.sin(a)*lz,y+dy*h/2,z-math.sin(a)*lx+math.cos(a)*lz)))
        for face in ((0,3,2,1),(4,5,6,7),(0,1,5,4),(3,7,6,2),(0,4,7,3),(1,2,6,5)):
            faces.append(tuple(idx+i for i in face));indices.append(materials.index(mat))
        if sign:
            text=bpy.data.curves.new('Lettering','FONT');text.body=piece['mat'][2];text.font=font
            text.align_x='CENTER';text.align_y='CENTER'
            o=bpy.data.objects.new('Sign',text);scene.collection.objects.link(o)
            o.location=pos((x+math.sin(a)*(.06+d/2),y,z+math.cos(a)*(.06+d/2)))
            o.rotation_euler=(math.pi/2,0,a)
            text.materials.append(material('ivory'));bpy.context.view_layer.update()
            local=o.bound_box
            width=max(v[0] for v in local)-min(v[0] for v in local)
            height=max(v[1] for v in local)-min(v[1] for v in local)
            text.size=min(w*.92/max(.01,width),h*.78/max(.01,height))
        if 'light' in piece:
            tint=colour(piece['light'][2])[:3]
            light('Lamp',(x,y-.13,z),500 if piece['light'][2]=='paper' else 380,tint,4.3)
        if piece['key']=='Daylight':
            o=light('Window',(x,y,z+.62),230,(.79,.87,1),w*.58)
            o.rotation_euler=(math.radians(-66),0,0)
    mesh=bpy.data.meshes.new('Fixtures');mesh.from_pydata(vertices,[],faces);mesh.update()
    o=bpy.data.objects.new('Fixtures',mesh);scene.collection.objects.link(o)
    for key in materials:o.data.materials.append(material(key))
    for f,i in zip(mesh.polygons,indices):f.material_index=i
    cam=bpy.data.cameras.new('Player eye');eye=bpy.data.objects.new('Player eye',cam)
    scene.collection.objects.link(eye);scene.camera=eye;cam.lens=18
    position,target=CAMERAS[room.id];eye.location=pos(position)
    eye.rotation_euler=(pos(target)-eye.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(OUT/(room.id+'.png'));bpy.ops.render.render(write_still=True)

selection = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ROOMS
for room_id in selection:
    render(ROOMS[room_id])
