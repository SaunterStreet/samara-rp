"""Partition triangles by original material and spatial median. Preserve corner attributes."""
from collections import defaultdict
import math
import numpy as np
import bpy
from mathutils import Matrix, Vector
from sources import S, QA, ROOT, read


def array(items, field, width, dtype=np.float32):
    data = np.empty(len(items)*width, dtype=dtype)
    items.foreach_get(field, data)
    return data.reshape(-1,width)


def coordinates(obj):
    m=np.array(obj.matrix_world)
    return array(obj.data.vertices,'co',3) @ m[:3,:3].T + m[:3,3]


def bounds(obs):
    pts=[coordinates(o) for o in obs if len(o.data.vertices)]
    return np.array([np.min([p.min(0) for p in pts],0),np.max([p.max(0) for p in pts],0)])


def align(obs,row):
    name=row['asset']
    if row.get('dimensions'):
        x,y,z=row['dimensions'];target=np.array([[-x/2,-y/2,0],[x/2,y/2,z]])
    else:
        target=np.array(read(QA/'results'/(name+'.json'))['bounds']).reshape(2,3)
    yaw=row['config'].get('yaw_deg',0)+row['metadata'].get('final_front_correction_deg',0)
    for file,key in [('repair','frame'),('actual-entry-yaw','')]:
        path=ROOT/'.research/preimport-work'/name/(file+'.json')
        if path.exists():
            data=read(path)
            yaw+=(data.get(key,data)).get('yaw_degrees',0)
    # Original v3 civic and centre recipes face -Y. The current delivery faces +Y.
    if not row['config'] and (name.startswith(('Center_','Depot_','Night_school')) or name in ('Police_RP','Clinic_RP','Administration_RP','car-showroom')):
        yaw=180
    def spin(degrees):
        rot=Matrix.Rotation(math.radians(degrees),4,'Z')
        for o in obs:o.matrix_world=rot@o.matrix_world
        bpy.context.view_layer.update()
    if name.startswith("GasStation_"):yaw=180
    spin(yaw)
    size=np.maximum(np.diff(bounds(obs),axis=0)[0],1e-6)
    wanted=np.diff(target,axis=0)[0]
    def aspect(s): return abs(math.log((s[0]/s[1])/(wanted[0]/wanted[1])))
    if not name.startswith("GasStation_") and aspect(size[[1,0,2]])+.08<aspect(size):
        spin(90); yaw+=90
    bb=bounds(obs)
    ratios=wanted/np.maximum(bb[1]-bb[0],1e-6)
    spread=max(ratios)/min(ratios)
    # No anisotropic crushing of a different original to fit a historic shell.
    # Authored civic facades have a recorded change of floor pitch.
    # Their footprint remains uniform in plan.
    planned=row['asset'].startswith('Center_') and abs(ratios[0]/ratios[1]-1)<.035 and spread<1.4
    from budgets import BASELINE
    revised=BASELINE.get(name,[None])[-1]!="В поставке"
    scales=np.repeat(ratios[2],3) if revised else (ratios if spread<1.035 or planned else np.repeat(np.median(ratios),3))
    if name.startswith("GasStation_"):scales=np.ones(3)
    pivot=(bb[0]+bb[1])/2;pivot[2]=bb[0,2]
    frame=Matrix.Diagonal((*scales,1))@Matrix.Translation(-Vector(pivot))
    for o in obs:o.matrix_world=frame@o.matrix_world
    bpy.context.view_layer.update()
    return float(spread),yaw,np.max(np.abs(np.diff(bounds(obs),axis=0)[0]-wanted))/S


def group_arrays(obs, material_uv):
    groups=defaultdict(list)
    offset=0
    for o in obs:
        me=o.data;me.calc_loop_triangles()
        if not me.has_custom_normals:
            me.set_sharp_from_angle(angle=math.radians(30))
            for p in me.polygons:p.use_smooth=True
        loops=array(me.loop_triangles,'loops',3,np.int32)
        vi=array(me.loops,'vertex_index',1,np.int32).ravel()
        slots=array(me.loop_triangles,'material_index',1,np.int32).ravel()
        pos=coordinates(o)
        normals=array(me.corner_normals,'vector',3) @ np.linalg.inv(np.array(o.matrix_world)[:3,:3])
        normals/=np.maximum(np.linalg.norm(normals,axis=1)[:,None],1e-12)
        if o.matrix_world.to_3x3().determinant()<0: loops=loops[:,[0,2,1]]
        for i in np.unique(slots):
            m=me.materials[int(i)] if i<len(me.materials) else None
            idx=loops[slots==i]
            uvname=material_uv.get(m,'')
            layer=me.uv_layers.get(uvname) or me.uv_layers.active
            uv=array(layer.uv,'vector',2)[idx] if layer else np.zeros((*idx.shape,2))
            groups[m].append(np.concatenate((pos[vi[idx]],normals[idx],uv,(vi[idx]+offset)[:,:,None]),axis=2).astype('f'))
        offset+=len(me.vertices)
    return {m:np.concatenate(rows) for m,rows in groups.items()}


def chunks(data):
    if len(data)<=10000:yield data;return
    centers=data[:,:,:3].mean(1)
    order=centers[:,np.ptp(centers,axis=0).argmax()].argsort(kind='stable')
    half=len(order)//2
    yield from chunks(data[order[:half]])
    yield from chunks(data[order[half:]])


def build_part(name, data, material):
    corners=data.reshape(-1,9)
    _,first,indices=np.unique(corners[:,8],return_index=True,return_inverse=True)
    positions=corners[first,:3]
    polygons=indices.reshape(-1,3)
    # Some original mesh islands use the same vertex triple for opposite
    # surfaces with different corner normals or UVs. Roblox/FBX validators
    # may discard these faces if they share the same vertex indices.
    _,unique_faces=np.unique(np.sort(polygons,axis=1),axis=0,return_index=True)
    repeated=np.setdiff1d(np.arange(len(polygons)),unique_faces)
    if len(repeated):
        duplicates=positions[polygons[repeated]].reshape(-1,3)
        polygons[repeated]=np.arange(len(positions),len(positions)+len(duplicates)).reshape(-1,3)
        positions=np.concatenate((positions,duplicates))
    me=bpy.data.meshes.new(name)
    me.from_pydata(positions.tolist(),[],polygons.tolist())
    me.update()
    me.uv_layers.new(name='UVMap').uv.foreach_set('vector',np.ascontiguousarray(corners[:,6:8]).ravel())
    me.polygons.foreach_set('use_smooth',np.ones(len(me.polygons),dtype=bool))
    me.normals_split_custom_set(corners[:,3:6].tolist())
    me.materials.append(material)
    o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o)
    return o
