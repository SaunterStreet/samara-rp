"""Two daylight cameras in metres. The detail camera is 10 studs from a ray-hit facade."""
import math
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mesh import bounds
from sources import S


def cameras(obs, entry=None):
    bb=bounds(obs);d=bb[1]-bb[0];center=Vector((0,0,bb[0,2]+d[2]*.45))
    direction=Vector((-.64,1,.46)).normalized()
    wide=center+direction*(sum(d*d)**.5*1.56)
    z=5.5*S
    ez=min(z,bb[1,2]*.64)
    x=(entry or {}).get('x',0)
    pump=next((o for o in obs if o.name=="Details_Pump"),None)
    if pump:x=float(bounds([pump]).mean(0)[0])
    # Find the visible surface at the actual camera target instead of using
    # the plot boundary (porches, open sheds and detached wings vary).
    dg=bpy.context.evaluated_depsgraph_get()
    def front(x):
        start=Vector((x,bb[1,1]+2,ez))
        hit,location,*_=bpy.context.scene.ray_cast(dg,start,Vector((0,-1,0)))
        return location.y if hit else None
    hits=[(xx,front(xx)) for xx in (x,0,-d[0]*.12,d[0]*.12,-d[0]*.28,d[0]*.28)]
    valid=[(xx,yy) for xx,yy in hits if yy is not None]
    if not valid:
        for k in range(65):
            xx=bb[0,0]+(k+.5)/65*d[0];yy=front(xx)
            if yy is not None:valid.append((xx,yy))
    if pump and front(x) is not None:valid=[(x,front(x))]
    x,y=max(valid,key=lambda p:p[1]-.08*abs(p[0]-x)) if valid else (0,None)
    if y is None: y=bb[1,1]
    target=Vector((x,y,ez))
    return [(wide,center),(Vector((x,y+10*S,z)),target)]


def render(cams,folder,prefix):
    sc=bpy.context.scene
    sc.render.engine='CYCLES';sc.cycles.samples=4;sc.cycles.use_denoising=True
    sc.cycles.use_adaptive_sampling=False;sc.cycles.seed=41
    sc.world=bpy.data.worlds.new('Daylight');sc.world.use_nodes=True
    bg=sc.world.node_tree.nodes.get('Background')
    bg.inputs[0].default_value=(.67,.77,.90,1);bg.inputs[1].default_value=.82
    sun=bpy.data.lights.new('Afternoon','SUN');sun.energy=2;sun.angle=.08
    o=bpy.data.objects.new('Afternoon',sun);sc.collection.objects.link(o)
    o.rotation_euler=Vector((.48,-.65,-.85)).to_track_quat('-Z','Y').to_euler()
    camera=bpy.data.cameras.new('Preview');cam=bpy.data.objects.new('Preview',camera);sc.collection.objects.link(cam);sc.camera=cam
    sc.render.resolution_x=640;sc.render.resolution_y=420;sc.render.resolution_percentage=100
    sc.render.image_settings.file_format='PNG';sc.view_settings.view_transform='AgX'
    for i,(location,target) in enumerate(cams):
        camera.type='PERSP';camera.lens=37 if i==0 else 28
        cam.location=location;cam.rotation_euler=(target-location).to_track_quat('-Z','Y').to_euler()
        sc.render.filepath=str(folder/(prefix+('-wide.png','-eye.png')[i]))
        bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam,do_unlink=True);bpy.data.objects.remove(o,do_unlink=True)
