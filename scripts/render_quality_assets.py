"""Authoring QA only; Blender images never replace native Studio acceptance."""
from pathlib import Path
import bpy
from mathutils import Vector
ROOT=Path(__file__).resolve().parent.parent
scene=bpy.context.scene
camera=scene.camera
assets={o.name:o for o in scene.objects if o.type=='MESH' and o.name!='PreviewGround'}
scene.cycles.samples=12
scene.render.resolution_x,scene.render.resolution_y,scene.render.resolution_percentage=640,640,100
import sys
names=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ['PanelFive','PanelNine','BrickCourt','ModernCourt','HistoricCourt','PrivateDuplex','ParkedBusBody','ParkedVanBody','ParkedHatchBody','Kiosk']
for name in names:
    target=assets[name]
    for obj in assets.values():obj.hide_render=obj!=target
    ground=scene.objects.get('PreviewGround')
    ground.location=Vector((target.location.x,target.location.y,.5))
    copies=[]
    if name.startswith("Parked"):
        base,track={"ParkedBusBody":(20,9.2),"ParkedVanBody":(9.2,7.5),"ParkedHatchBody":(7,7.1)}[name]
        for side in(-1,1):
            for axle in(-1,1):
                wheel=assets["CarWheel"].copy();bpy.context.collection.objects.link(wheel)
                wheel.location=target.location+Vector((side*track/2,axle*base/2,-1.15))
                wheel.hide_render=False;copies.append(wheel)
        ground.location.z=-2.15
    size=max(target.dimensions)
    focus=target.location+Vector((0,0,target.dimensions.z*.45))
    camera.location=focus+Vector((1.2,1.8,.9)).normalized()*size*3
    camera.rotation_euler=(focus-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.ortho_scale=size*1.4
    scene.render.filepath=str(ROOT/f'assets/previews/Goal6_{name}.png')
    bpy.ops.render.render(write_still=True)
    for wheel in copies:bpy.data.objects.remove(wheel,do_unlink=True)
