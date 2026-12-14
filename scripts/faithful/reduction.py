import math
import bmesh
import bpy

def protected_reduce(obs, cap):
    count=lambda o:sum(len(p.vertices)-2 for p in o.data.polygons)
    for o in obs:
        if count(o)<10:continue
        o.data=o.data.copy() if o.data.users>1 else o.data
        # glTF often duplicates every triangle corner. Weld coincident source
        # positions first; UVs and normals remain per-loop attributes.
        bm=bmesh.new();bm.from_mesh(o.data)
        bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=1e-7);bm.to_mesh(o.data);bm.free()
        bpy.context.view_layer.objects.active=o
        mod=o.modifiers.new('Coplanar','DECIMATE');mod.decimate_type='DISSOLVE'
        mod.angle_limit=math.radians(.15);mod.delimit={'NORMAL','MATERIAL','SEAM','SHARP','UV'}
        bpy.ops.object.modifier_apply(modifier=mod.name)
    before=sum(count(o) for o in obs)
    if before>cap:
        for o in obs:
            if all(len(f.vertices)==3 for f in o.data.polygons):continue
            bpy.context.view_layer.objects.active=o
            triangulate=o.modifiers.new('Explicit triangle budget','TRIANGULATE')
            triangulate.keep_custom_normals=True
            bpy.ops.object.modifier_apply(modifier=triangulate.name)
    if before<=cap:return
    for o in obs:
        if count(o)<8:continue
        o.data=o.data.copy() if o.data.users>1 else o.data
        bm=bmesh.new();bm.from_mesh(o.data);bm.verts.ensure_lookup_table()
        uv=bm.loops.layers.uv.active
        locks=set()
        for e in bm.edges:
            seam=e.seam or not e.is_manifold or not e.smooth
            if e.is_manifold:
                a,b=e.link_faces
                seam=seam or a.material_index!=b.material_index or e.calc_face_angle(0)>.52
                if uv and not seam:
                    l,r=e.link_loops
                    for v in e.verts:
                        def coord(loop):return (loop if loop.vert==v else loop.link_loop_next)[uv].uv
                        if (coord(l)-coord(r)).length_squared>1e-10:seam=True;break
            if seam:locks.update(v.index for v in e.verts)
        interior=[v.index for v in bm.verts if v.index not in locks]
        bm.free();bpy.context.view_layer.objects.active=o
        mod=o.modifiers.new('UV and silhouette weighted collapse','DECIMATE')
        if interior and locks:
            group=o.vertex_groups.new(name='PreferInterior');group.add(interior,1,'REPLACE')
            mod.vertex_group=group.name;mod.vertex_group_factor=1000
        mod.ratio=max(.001,min(1,(cap*.994)/before));mod.use_collapse_triangulate=True
        bpy.ops.object.modifier_apply(modifier=mod.name)
    # Several disconnected material islands can prevent the first ratio from
    # reaching the aggregate budget. Re-evaluate the measured count each pass.
    for weight in (35, 5, 1):
        actual=sum(count(o) for o in obs)
        if actual<=cap:break
        for o in obs:
            if count(o)<6:continue
            bpy.context.view_layer.objects.active=o
            mod=o.modifiers.new('Remaining protected islands','DECIMATE')
            mod.ratio=max(.001,min(.96,(cap*.95)/actual))
            if o.vertex_groups.get('PreferInterior'):
                mod.vertex_group='PreferInterior';mod.vertex_group_factor=weight
            mod.use_collapse_triangulate=True
            bpy.ops.object.modifier_apply(modifier=mod.name)

def retriangulate_tiles(groups, prepared):
    """Remove redundant coplanar edges that UV clipping inserted. Vertices do not move."""
    import numpy as np
    from mesh import build_part,group_arrays
    result={}
    for material,tri in groups.items():
        if len(tri)<8:result[material]=tri;continue
        tri=tri.copy();corners=tri.reshape(-1,9)
        _,ids=np.unique(corners[:,:8].round(6),axis=0,return_inverse=True)
        corners[:,8]=ids
        obj=build_part('TileCut',tri,prepared[material][0])
        bpy.context.view_layer.objects.active=obj
        modifier=obj.modifiers.new('Remove redundant coplanar tile edges','DECIMATE')
        modifier.decimate_type='DISSOLVE';modifier.angle_limit=1e-5
        modifier.delimit={'UV','NORMAL','SEAM','SHARP','MATERIAL'}
        bpy.ops.object.modifier_apply(modifier=modifier.name)
        result[material]=next(iter(group_arrays([obj],{}).values()))
        bpy.data.objects.remove(obj,do_unlink=True)
    return result
