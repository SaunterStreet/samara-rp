"""Clip original triangles in unwrapped UV space. Only texture addresses wrap."""
import math
from collections import defaultdict
import numpy as np

def clipped(poly, axis, bound, direction):
    out=[]
    prev=poly[-1]; pd=(prev[axis]-bound)*direction
    for cur in poly:
        cd=(cur[axis]-bound)*direction
        if (cd>=0)!=(pd>=0):
            out.append(prev+(cur-prev)*(pd/(pd-cd)))
        if cd>=0:out.append(cur)
        prev,pd=cur,cd
    return out

def split(tris, grid):
    result=defaultdict(list)
    gx,gy=grid
    uvs=tris[:,:,6:8].astype(float)*grid
    lo=np.floor(uvs.min(1)+1e-7).astype(int)
    hi=np.maximum(lo,np.ceil(uvs.max(1)-1e-7).astype(int)-1)
    for index,tri in enumerate(tris):
        x0,y0=lo[index];x1,y1=hi[index]
        if (x1-x0+1)*(y1-y0+1)>12000:
            raise ValueError('UV одного треугольника требует более 12 000 отдельных тайлов')
        base=tri.astype(float);base[:,6:8]=uvs[index]
        for x in range(x0,x1+1):
            for y in range(y0,y1+1):
                poly=list(base)
                for axis,edge,side in ((6,x,1),(6,x+1,-1),(7,y,1),(7,y+1,-1)):
                    if not poly:break
                    if (axis==6 and x0!=x1) or (axis==7 and y0!=y1):
                        poly=clipped(poly,axis,edge,side)
                for i in range(1,len(poly)-1):
                    t=np.array([poly[0],poly[i],poly[i+1]])
                    d=t[1:,:3]-t[0,:3]
                    if np.linalg.norm(np.cross(*d))<1e-10:continue
                    t[:,6:8]-=(x,y)
                    result[x%gx,y%gy].append(t)
    for key,rows in result.items():
        data=np.asarray(rows,dtype='f');v=data.reshape(-1,9)
        v[:,3:6]/=np.maximum(np.linalg.norm(v[:,3:6],axis=1)[:,None],1e-12)
        # Each clipped corner has its authored/interpolated split normal.
        # Welding merely coincident but unrelated source faces creates
        # non-manifold fans in Blender's custom-normal builder.
        v[:,8]=np.arange(len(v))
        yield key,data
