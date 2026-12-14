# -*- coding: utf-8 -*-
"""Original parked hatchback, light van and urban bus shells.

Wheels are shared instances of CarWheel at runtime. No seats, motors or car kernels.
"""
from asset_library.quality_commercial import bevel
from asset_library.quality_vehicles import pane
import bpy
import math


def paint(obj):
    source=bpy.data.materials.get('vehiclePaint')
    if source is None:
        source=bpy.data.materials['teal'].copy()
        source.name='vehiclePaint'
        source['tint_group']='VehiclePaint'
    for i,mat in enumerate(list(obj.data.materials)):
        if mat and mat.name=='teal':obj.data.materials[i]=source
    return obj


def arches(g, Geometry, name, positions):
    shell=g.build(name+'Workpiece')
    for y in positions:
        bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=1.64,depth=14,
            location=(0,y,-1.15),rotation=(0,math.pi/2,0))
        cutter=bpy.context.object
        mod=shell.modifiers.new('Actual wheel clearance','BOOLEAN')
        mod.operation,mod.object='DIFFERENCE',cutter
        bpy.context.view_layer.objects.active=shell
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(cutter,do_unlink=True)
    g=Geometry();mesh=shell.data
    g.mesh([tuple(v.co)for v in mesh.vertices],[tuple(p.vertices)for p in mesh.polygons],'teal')
    bpy.data.objects.remove(shell,do_unlink=True)
    return g


def hatch(Geometry):
    g=Geometry()
    # Compact five-door hatchback, upright rear, short bonnet, sloped screen.
    sections=[(-5.9,3.0,.7),(-5.4,3.5,1.0),(-3,3.65,1.1),(3.8,3.6,.9),(5.8,3.1,.6)]
    v=[]
    for y,w,h in sections:
        v.extend([(-w,y,-.6),(w,y,-.6),(w,y,h),(-w,y,h)])
    g.mesh(v,[(0,3,2,1)]+[(i*4+k,i*4+(k+1)%4,(i+1)*4+(k+1)%4,(i+1)*4+k)for i in range(4)for k in range(4)]+[(16,17,18,19)],'teal')
    g=arches(g,Geometry,'Hatch',(-3.5,3.5))
    g.box((0,-1.4,3.2),(5.7,5.5,.25),'teal')
    pane(g,[(-3.2,2.8,1),(3.2,2.8,1),(2.8,1.2,3.1),(-2.8,1.2,3.1)],'glass')
    pane(g,[(-3.1,-5.3,1.1),(-2.8,-4.2,3.1),(2.8,-4.2,3.1),(3.1,-5.3,1.1)],'glass')
    for side in(-1,1):
        pane(g,[(side*3.4,2.5,1.1),(side*3.4,-5,1.1),(side*2.85,-4.1,3.1),(side*2.85,1.1,3.1)],'glass')
        for y in(-4.3,-.6,1.9):g.tube((side*3.6,y,0),(side*3.4,y,1.1),.025,'dark',5)
        g.tube((side*3.4,-.6,1.1),(side*2.85,-.6,3.1),.09,'teal',6)
        for y in(-1.5,1):g.box((side*3.68,y,.7),(.06,.55,.1),'silver')
        g.box((side*2.1,5.7,.6),(1.6,.12,.5),'white')
        g.box((side*2.9,-5.75,1.05),(.4,.12,1.2),'red')
        g.box((side*3.9,1.5,1.3),(.5,.7,.4),'teal')
    for y in(-5.8,5.8):g.box((0,y,-.23),(6.5,.35,.35),'dark')
    g.box((0,5.96,.15),(2.8,.1,.5),'dark')
    g.box((0,-5.97,.5),(2,.08,.45),'cream')
    return paint(bevel(g.build('ParkedHatchBody'),.05,1))


def van(Geometry):
    g=Geometry()
    g.box((0,-2.625,1.8),(7.5,8.25,5.4),'teal')
    g.box((0,4.1,.55),(7.3,5.2,2.7),'teal')
    g=arches(g,Geometry,'Van',(-4.6,4.6))
    pane(g,[(-3.4,6.7,1.6),(3.4,6.7,1.6),(3.2,4.5,4.25),(-3.2,4.5,4.25)],'glass')
    g.box((0,2.98,4.35),(6.8,2.95,.3),'teal')
    for side in(-1,1):
        pane(g,[(side*3.7,6.4,1.5),(side*3.7,1.5,1.5),(side*3.3,1.5,4.2),(side*3.2,4.4,4.2)],'glass')
        g.box((side*3.95,5.3,2.3),(.45,1.0,.8),'dark')
        for y in(1.3,-4.9):g.tube((side*3.78,y,-.5),(side*3.78,y,4.4),.025,'dark',5)
        g.box((side*3.83,-1.7,2.3),(.05,6.1,.08),'silver')
        g.box((side*3.85,-3.9,1.8),(.06,.8,.12),'dark')
        g.box((side*2.7,6.8,.6),(1.2,.1,.8),'white')
        g.box((side*3.1,-6.8,1.6),(.6,.1,1.7),'red')
    g.tube((0,-6.8,-.4),(0,-6.8,4.4),.025,'dark',5)
    for y in(-6.85,6.85):g.box((0,y,-.35),(7.4,.35,.4),'dark')
    g.box((0,6.99,.6),(3,.08,.6),'dark')
    return paint(bevel(g.build('ParkedVanBody'),.07,1))


def bus(Geometry):
    g=Geometry();w=9.5;length=31
    g.box((0,0,.4),(w,length,2.4),'teal')
    g=arches(g,Geometry,'Bus',(-10,10))
    g.box((0,0,5.5),(w,length,.65),'cream')
    g.box((0,0,3.0),(w-.25,length-.2,3.0),'dark')
    for side in(-1,1):
        for i in range(7):
            y=-13+i*4.3
            g.box((side*(w/2+.02),y,3.4),(.08,3.9,3.0),'glass')
            g.box((side*(w/2+.08),y-2.04,3.5),(.15,.14,3.8),'cream')
        g.box((side*(w/2+.1),0,1.4),(.14,length,.2),'yellow')
        g.box((side*5.1,13.3,3.6),(.55,1.3,.65),'dark')
        for y in(-12,12):g.box((side*3.9,y,.2),(.65,1.1,.9),'white' if y>0 else 'red')
    for y in(-15.55,15.55):
        g.box((0,y,3.6),(8.8,.08,2.9),'glass')
        g.box((0,y,5.3),(8.8,.1,.7),'dark')
        g.box((0,y,-.5),(9,.3,.4),'dark')
    # Door black surround and paired tall glazing create a recognizable low-floor bus.
    for y in(-1,11):
        g.box((4.85,y,2.3),(.12,3.6,5.0),'dark')
        for dy in(-.85,.85):g.box((4.94,y+dy,2.7),(.05,1.5,3.6),'glass')
    for x in(-2,2):g.box((x,-3,6.0),(2.7,7,.55),'cream')
    return paint(bevel(g.build('ParkedBusBody'),.08,1,min_length=6))


def build(Geometry):
    return [hatch(Geometry),van(Geometry),bus(Geometry)]
