"""Blender preview QA: render the authored library and selected close views."""
from pathlib import Path
import bpy
from mathutils import Vector

ROOT=Path(__file__).resolve().parent.parent
scene=bpy.context.scene
camera=scene.camera
camera.data.clip_end=5000
scene.cycles.samples=24
scene.render.filepath=str(ROOT/'assets/previews/library.png')
bpy.ops.render.render(write_still=True)
assets={o.name:o for o in scene.objects if o.type=='MESH'and o.name!='PreviewGround'}
for name in ('Khrushchev5','Panel9','MerchantHouse','VolnaBody','DeliveryMopedBody','Pharmacy','Bakery','CourtyardWing','Playground','TrafficMast','MerchantPassage'):
    target=assets[name]
    for obj in assets.values():obj.hide_render=obj!=target
    wheels=[]
    if name in ('VolnaBody','DeliveryMopedBody'):
        wheel=assets['CarWheel'if name=='VolnaBody'else 'MopedWheel']
        positions=[(x,y,-1.15)for x in (-3.6,3.6)for y in (-4,4)]if name=='VolnaBody'else[(0,y,-.95)for y in(-2,2)]
        for position in positions:
            copy=wheel.copy();bpy.context.collection.objects.link(copy)
            copy.location=target.location+Vector(position);copy.hide_render=False;wheels.append(copy)
    ground=scene.objects.get("PreviewGround")
    if ground:
        ground.location.z = -3 if wheels else 0
    size=max(target.dimensions)
    focus=target.location+Vector((0,0,target.dimensions.z*.45))
    camera.location=focus+Vector((1.2,1.8,1.0)).normalized()*size*3
    camera.rotation_euler=(focus-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.ortho_scale=size*1.65
    scene.render.resolution_x,scene.render.resolution_y=1100,900
    scene.render.filepath=str(ROOT/f'assets/previews/{name}.png')
    bpy.ops.render.render(write_still=True)
    for obj in wheels:bpy.data.objects.remove(obj,do_unlink=True)
