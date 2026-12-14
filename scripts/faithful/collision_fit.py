"""Measure exterior solid volumes against final Blender triangles, in Studio studs."""
import numpy as np
from mathutils.bvhtree import BVHTree
from mathutils import Vector

def fit(name,groups,role_bounds=None):
    tris=np.concatenate([g[:,:,:3] for g in groups.values()]);pts=tris.reshape(-1,3)
    low,high=pts.min(0),pts.max(0)
    out={}
    def add(label,lo,hi):
        extent=(np.array(hi)-lo)/.28
        if min(extent)<.015:return
        c=(np.array(hi)+lo)/.56
        out[label]={'center':[-float(c[0]),float(c[2]),float(c[1])],'size':extent[[0,2,1]].tolist(),'rotation':[1,0,0,0,1,0,0,0,1],'canCollide':True,'canQuery':True}
    if role_bounds:
        for k,bb in role_bounds.items():add(k,*bb)
    else:
        # Vertical surface samples recover separate houses, recessed facades and
        # variable rooflines. Empty cells remain traversable.
        step=max(*(high[:2]-low[:2]))/18
        nx,ny=np.maximum(1,np.ceil((high[:2]-low[:2])/max(.02,step)).astype(int))
        dx,dy=(high[:2]-low[:2])/[nx,ny]
        tree=BVHTree.FromPolygons(pts.tolist(),np.arange(len(pts)).reshape(-1,3).tolist(),all_triangles=True)
        cell=np.zeros((nx,ny),dtype=int)
        for x in range(nx):
            for y in range(ny):
                levels=[]
                for a,b in ((.5,.5),(.2,.25),(.8,.75)):
                    hit,*_=tree.ray_cast(Vector((low[0]+(x+a)*dx,low[1]+(y+b)*dy,high[2]+1)),Vector((0,0,-1)))
                    if hit is not None:levels.append(hit.z-low[2])
                if len(levels)>=2 and np.median(levels)>.025:
                    cell[x,y]=max(1,min(6,round(6*np.median(levels)/max(.01,high[2]-low[2]))))
        for x in range(nx):
            for y in range(ny):
                h=cell[x,y]
                if not h:continue
                end=x+1
                while end<nx and cell[end,y]==h:end+=1
                top=y+1
                while top<ny and np.all(cell[x:end,top]==h):top+=1
                cell[x:end,y:top]=0
                add('Body_%02d'%len(out),np.array([low[0]+x*dx,low[1]+y*dy,low[2]]),np.array([low[0]+end*dx,low[1]+top*dy,low[2]+h*(high[2]-low[2])/6]))
        if not out:add('Body',low,high)
    return {'asset':name,'units':'stud','frame':'Studio model-local (-x,z,y)/0.28; facade +Z','source':'final geometry','boxes':out}
