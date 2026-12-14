"""Original Volzhanka EMU. Blender CLI; 1 unit = 1 stud, +Y front, +Z up."""
import bpy, math, json
from pathlib import Path
from mathutils import Vector
bpy.context.preferences.filepaths.save_version=0
out=Path(__file__).resolve().parents[1]/'assets/first-minutes';out.mkdir(exist_ok=True)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def material(name,rgb,metal=0):
 m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*rgb,1);p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=.32;return m
cream=material('Warm ivory',(.78,.77,.68));blue=material('Volga blue',(.055,.22,.38),.45);glass=material('Blue glass',(.035,.075,.105),.5);rubber=material('Rubber',(.025,.03,.035));steel=material('Steel',(.28,.32,.35),.8);lamp=material('Lamps',(.95,.79,.42))
def box(name,pos,size,mat,bevel=.04):
 bpy.ops.mesh.primitive_cube_add(size=1,location=pos);o=bpy.context.object;o.name=name;o.dimensions=size;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(mat)
 if bevel:
  mod=o.modifiers.new('Panel edge radii','BEVEL');mod.width=bevel;mod.segments=2;bpy.context.view_layer.objects.active=o;bpy.ops.object.modifier_apply(modifier=mod.name)
 return o
def beam(name,a,b,r,mat):
 d=Vector(b)-Vector(a);bpy.ops.mesh.primitive_cylinder_add(vertices=12,radius=r,depth=d.length,location=(Vector(a)+Vector(b))/2);o=bpy.context.object;o.name=name;o.rotation_euler=d.to_track_quat('Z','Y').to_euler();o.data.materials.append(mat)
for car in range(3):
 y=-car*33
 box('Rounded carriage',(0,y,4.7),(8.6,30,6.4),cream,.35)
 box('Curved roof',(0,y,8),(8.65,30,.9),steel,.4)
 box('Underframe',(0,y,1.5),(7.4,27,1.2),steel,.12)
 for side in [-1,1]:
  box('Waist paint',(side*4.32,y,3),( .12,29.8,1.2),blue)
  for z in [-11,11]:
   box('Door surround',(side*4.36,y+z,4.4),(.12,2.7,5.1),steel)
   for split in [-1,1]:
    box('Sliding door',(side*4.44,y+z+split*.64,4.4),(.1,1.23,4.9),blue)
    box('Door glazing',(side*4.51,y+z+split*.64,5.5),(.05,.94,1.7),glass)
  for z in [-7.5,-3.75,0,3.75,7.5]:
   box('Window gasket',(side*4.35,y+z,5.7),(.13,3.2,2.35),rubber)
   box('Window frame',(side*4.44,y+z,5.7),(.12,3,2.15),steel)
   box('Recessed window',(side*4.52,y+z,5.7),(.05,2.8,1.95),glass)
   box('Window divider',(side*4.56,y+z,5.85),(.06,2.8,.07),steel)
 for bogie in [-9.4,9.4]:
  box('Bogie frame',(0,y+bogie,1.05),(6.7,5.7,.65),steel)
  for axle in [-1.7,1.7]:
   beam('Axle',(-3.5,y+bogie+axle,.95),(3.5,y+bogie+axle,.95),.18,steel)
   for side in [-1,1]:
    beam('Steel wheel',(side*3.3-.22,y+bogie+axle,.95),(side*3.3+.22,y+bogie+axle,.95),.88,rubber)
    beam('Wheel hub',(side*3.3-.24,y+bogie+axle,.95),(side*3.3+.24,y+bogie+axle,.95),.38,steel)
 for z in [-6,0,6]:box('Roof ventilator',(0,y+z,8.65),(2.7,1.6,.45),steel)
 if car==1:
  for side in [-1,1]:
   beam('Pantograph lower',(side*1.2,y-2,8.7),(side*1.2,y,10.3),.09,steel)
   beam('Pantograph upper',(side*1.2,y,10.3),(side*1.2,y-2,11.8),.09,steel)
  beam('Contact strip',(-2.5,y-2,11.8),(2.5,y-2,11.8),.12,steel)
 if car<2:box('Gangway',(0,y-16.5,4.3),(5.6,3.1,5.8),rubber,.15)
for end,y,direction in [('Front',15.2,1),('Rear',-81.2,-1)]:
 box(end+' cab',(0,y,4.6),(8.3,2.3,6.1),blue,.45)
 for x in [-1.85,1.85]:
  box('Windscreen gasket',(x,y+direction*1.18,6.1),(3.45,.15,2.55),rubber,.14)
  box('Windscreen',(x,y+direction*1.3,6.1),(3.18,.1,2.27),glass,.12)
  beam('Wiper',(x-.7,y+direction*1.4,5.4),(x+.5,y+direction*1.4,6.1),.04,steel)
 for x in [-2.8,2.8]:box('Headlamp',(x,y+direction*1.3,3.3),(1.2,.2,.7),lamp,.18)
 box('Destination panel',(0,y+direction*1.3,7.65),(3.8,.15,.55),rubber)
 box('Buffer beam',(0,y+direction*1.2,1.6),(7.8,.6,.7),steel)
 box('Coupler',(0,y+direction*2,1.4),(1,2,.6),steel)
# Six material batches; no uploaded mesh may exceed 20k triangles.
for mat in [cream,blue,glass,rubber,steel,lamp]:
 bpy.ops.object.select_all(action='DESELECT')
 group=[o for o in bpy.data.objects if o.type=='MESH' and o.data.materials and o.data.materials[0]==mat]
 for o in group:o.select_set(True)
 bpy.context.view_layer.objects.active=group[0];bpy.ops.object.join();group[0].name=mat.name.replace(' ','_')
 bpy.context.scene.cursor.location=(0,0,0);bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
 assert sum(len(p.vertices)-2 for p in group[0].data.polygons)<20000
bpy.ops.object.select_all(action='SELECT')
# Stable shared origin at track centre; geometry intentionally keeps carriage transforms.
for o in bpy.context.selected_objects:
 bpy.context.view_layer.objects.active=o;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
triangles=sum(len(p.vertices)-2 for o in bpy.context.selected_objects for p in o.data.polygons)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'volzhanka_emu.blend'))
bpy.ops.export_scene.gltf(filepath=str(out/'volzhanka_emu.glb'),export_format='GLB',export_animations=False)
bpy.ops.export_scene.fbx(filepath=str(out/'volzhanka_emu.fbx'),use_selection=True,apply_unit_scale=False,axis_forward='-Z',axis_up='Y',bake_anim=False)
(out/'manifest.json').write_text(json.dumps({'name':'Volzhanka EMU','author':'Samara RP — original procedural Blender source','external_content':False,'scale':'1 Blender unit = 1 Roblox stud','pivot':[0,0,0],'front':'Blender +Y / Roblox -Z','triangles':triangles,'materials':6,'carriages':3},indent=2))
assert triangles<45000,triangles
