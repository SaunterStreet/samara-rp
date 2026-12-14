"""Place the previous iteration's separate lettering on its measured support plane."""
import bpy
from pathlib import Path
from sources import LIB, QA, read

def transfer(row, obs):
    n=row['asset']
    if n in ('Factory_Workshop','Center_Cafe_Terrace','Dudo_Courier_Car','supermarket') or n.startswith('Night_post_office'):
        source=next(LIB.glob('*/'+n+'/prepared.json')).parent/'textures'
    else:return []
    added=[]
    for part in read(QA/'results'/(n+'.json'))['parts']:
        name=part['name']
        options=['polish_'+name+'.png','polish_'+name+'_face.png']
        paths=[source/key for key in options if (source/key).is_file()]
        if not paths:continue
        x,y,z,X,Y,Z=part['bounds']
        along_x=X-x>=Y-y
        if min(X-x,Y-y)>.1 or Z-z<.01:continue
        points=[(X,Y,z),(x,Y,z),(x,Y,Z),(X,Y,Z)] if along_x else [(X,y,z),(X,Y,z),(X,Y,Z),(X,y,Z)]
        if not along_x and x<0:points=[points[1],points[0],points[3],points[2]]
        me=bpy.data.meshes.new(name);me.from_pydata(points,[],[(0,1,2,3)]);me.update()
        uv=me.uv_layers.new()
        for loop,co in zip(uv.uv,[(0,0),(1,0),(1,1),(0,1)]):loop.vector=co
        m=bpy.data.materials.new('Lettering_'+name);m.use_nodes=True
        node=m.node_tree.nodes.new('ShaderNodeTexImage');node.image=bpy.data.images.load(str(paths[0]))
        m.node_tree.links.new(node.outputs['Color'],m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
        me.materials.append(m);o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);added.append(o)
    return added

def vehicle_marks(name,camera,folder):
    """Attach original fleet badges to measured source surfaces using review-camera rays."""
    from PIL import Image,ImageDraw,ImageFont
    from mathutils import Vector
    from math import tan
    from sources import ROOT
    markings={
        'Hondach_Hatch':[(.50,.547,.103,.059,'СМ 063')],
        'Taiota_Sedan':[(.50,.480,.048,.051,'ТАЙОТА')],
        'Volzhanka_21':[(.50,.728,.145,.074,'ВОЛЖАНКА'),(.50,.819,.115,.111,'СМ 021')],
        'In_Lug_699':[(.50,.545,.123,.173,'ЛУГ')],
    }
    if name not in markings:return []
    origin,target=camera;basis=(target-origin).to_track_quat('-Z','Y');dg=bpy.context.evaluated_depsgraph_get()
    def ray(u,v):
        d=basis@Vector(((u-.5)*36/28,(.5-v)*36/28*420/640,-1));d.normalize()
        hit,p,*_=bpy.context.scene.ray_cast(dg,origin,d)
        if not hit:raise ValueError('Не удалось измерить поверхность для шильдика')
        return p-d*(.09 if name=='Volzhanka_21' else .024)
    out=[]
    for i,(x,y,w,h,label) in enumerate(markings[name]):
        img=Image.new('RGB',(512,192),'#253b44');draw=ImageDraw.Draw(img)
        draw.rounded_rectangle((8,8,503,183),radius=13,outline='#e9d6a7',width=6)
        font=ImageFont.truetype(str(next((ROOT/'assets/sources/fonts/rubik').glob('*.ttf'))),80)
        box=draw.textbbox((0,0),label,font=font);draw.text(((512-box[2]-box[0])/2,(192-box[3]-box[1])/2),label,font=font,fill='#fff3cf')
        f=folder/('artwork_'+str(i)+'.png');img.save(f)
        mesh=bpy.data.meshes.new('FleetBadge');vs=[ray(x+dx*w,y+dy*h) for dx,dy in [(-.5,.5),(.5,.5),(.5,-.5),(-.5,-.5)]]
        mesh.from_pydata(vs,[],[(0,1,2,3)]);mesh.update();uv=mesh.uv_layers.new()
        for item,coord in zip(uv.uv,[(0,0),(1,0),(1,1),(0,1)]):item.vector=coord
        m=bpy.data.materials.new('FleetMark_'+str(i));m.use_nodes=True;node=m.node_tree.nodes.new('ShaderNodeTexImage');node.image=bpy.data.images.load(str(f))
        m.node_tree.links.new(node.outputs['Color'],m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
        mesh.materials.append(m);o=bpy.data.objects.new('FleetBadge',mesh);bpy.context.collection.objects.link(o);out.append(o)
    return out
