# -*- coding: utf-8 -*-
"""Small original far-bank mesh. World scaling supplies distance, not huge vertices."""
import math


def build(Geometry):
    g=Geometry();v=[];count=24
    for i in range(count+1):
        x=-80+160*i/count
        height=3.8+math.sin(i*.57)*1.3+math.sin(i*1.67)*.55
        v.extend([(x,-12,0),(x,0,height),(x,22,height*.8),(x,35,-.3)])
    faces=[]
    for i in range(count):
        for k in range(3):faces.append((i*4+k,(i+1)*4+k,(i+1)*4+k+1,i*4+k+1))
    for i in range(count):faces.append((i*4+3,(i+1)*4+3,(i+1)*4,i*4))
    faces.extend([(3,2,1,0),(count*4,count*4+1,count*4+2,count*4+3)])
    g.mesh(v,faces,'leafDark',True)
    # Shallow sand-colored lip separates the green far shore from distant water.
    for i in range(count):
        x=-80+160*i/count;xx=-80+160*(i+1)/count
        g.mesh([(x,-13,-.1),(xx,-13,-.1),(xx,-10,.25),(x,-10,.25)],[(0,1,2,3)],'stone')
    return [g.build('VolgaFarBank')]
