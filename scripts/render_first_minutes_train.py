import bpy
from mathutils import Vector
from pathlib import Path
out=Path('assets/first-minutes').resolve()
bpy.ops.wm.open_mainfile(filepath=str(out/'volzhanka_emu.blend'))
s=bpy.context.scene;s.render.engine='CYCLES';s.cycles.samples=16;s.render.resolution_x=1024;s.render.resolution_y=576;s.render.resolution_percentage=100
s.world.color=(.3,.3,.3)
for p,power,size in [((20,0,70),50000,60),((-30,-40,40),30000,50)]:
 bpy.ops.object.light_add(type='AREA',location=p);bpy.context.object.data.energy=power;bpy.context.object.data.shape='DISK';bpy.context.object.data.size=size
bpy.ops.object.camera_add();cam=bpy.context.object;s.camera=cam;cam.data.type='ORTHO'
for name,p,target,scale in [('side',(130,-33,16),(0,-33,4),110),('front',(0,100,17),(0,15,4),18),('rear',(65,-130,30),(0,-33,4),110),('three-quarter',(65,65,35),(0,-30,4),110)]:
 cam.location=p;cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.ortho_scale=scale;s.render.filepath=str(out/('train-'+name+'.png'));bpy.ops.render.render(write_still=True)
