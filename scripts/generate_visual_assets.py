"""Original parametric art library. Run with Blender --background --python this_file.

Front is Blender +Y, up +Z. Export to Roblox (x,z,-y), 1 Blender unit = 1 stud.
GLB + .blend are authoring/interchange assets; packed mesh data is the offline
Roblox importer payload, never a collection of substitute Roblox Parts.
"""
import base64
import hashlib
import json
import math
from pathlib import Path
import random
import struct
import sys

import bpy
import bmesh
from mathutils import Vector

ROOT = Path(__file__).resolve().parent.parent
EXPORT = ROOT / "assets/exports"
DATA = ROOT / "src/server/world/meshes"
for path in (EXPORT, DATA, ROOT / "assets/blender", ROOT / "assets/previews"):
    path.mkdir(parents=True, exist_ok=True)
random.seed(5721)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

PALETTE = {
    "plaster": ("d8c9ab", "Concrete"), "cream": ("eee5d3", "Concrete"),
    "warm": ("c89978", "Concrete"), "brick": ("965b46", "Brick"),
    "brickLight": ("b77859", "Brick"), "panel": ("b7b3a5", "Concrete"),
    "panelDark": ("858b88", "Concrete"), "stone": ("656b66", "Concrete"),
    "glass": ("52727d", "Glass"), "glassLight": ("8da6aa", "Glass"),
    "dark": ("293c43", "Metal"), "metal": ("59656a", "Metal"),
    "silver": ("b6c1be", "Metal"), "roof": ("4c595b", "Metal"),
    "wood": ("986d4d", "Wood"), "trunk": ("665446", "Wood"),
    "leaf": ("6f8652", "Grass"), "leafLight": ("94a368", "Grass"),
    "leafDark": ("506944", "Grass"), "terracotta": ("cb7453", "SmoothPlastic"),
    "teal": ("3c8589", "SmoothPlastic"), "navy": ("314b68", "SmoothPlastic"),
    "olive": ("6c7d49", "SmoothPlastic"), "white": ("f3eedc", "SmoothPlastic"),
    "yellow": ("dfb660", "SmoothPlastic"), "red": ("bf5447", "SmoothPlastic"),
    "rubber": ("252e31", "SmoothPlastic"), "lamp": ("f8df9a", "Neon"),
    "stationBlue": ("467fa6", "Glass"), "stationBlueLight": ("649abe", "Glass"),
    "stationBlueDark": ("284d68", "Glass"), "stationCore": ("3f637a", "Metal"),
    "ivoryStone": ("d9d3c1", "Concrete"), "clockFace": ("eeeadd", "SmoothPlastic"),
    "warmMetal": ("cab477", "Metal"), "rocketWhite": ("dddccf", "SmoothPlastic"),
    "rocketOrange": ("c7753b", "SmoothPlastic"),
}
MATERIALS = {}
def linear(c):
    return c / 12.92 if c < .04045 else ((c + .055) / 1.055) ** 2.4
for key, (hex_color, category) in PALETTE.items():
    rgb = tuple(int(hex_color[i:i+2], 16) / 255 for i in (0, 2, 4))
    material = bpy.data.materials.new(key)
    material.diffuse_color = (*map(linear, rgb), 1)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = material.diffuse_color
    shader.inputs["Roughness"].default_value = .24 if category == "Glass" else .72
    shader.inputs["Metallic"].default_value = .45 if category == "Metal" else 0
    material["srgb"] = rgb
    material["roblox_material"] = category
    MATERIALS[key] = material


class Geometry:
    def __init__(self):
        self.vertices, self.faces, self.materials, self.smooth = [], [], [], []

    def mesh(self, vertices, faces, material, smooth=False):
        start = len(self.vertices)
        self.vertices.extend(vertices)
        self.faces.extend([tuple(start + i for i in f) for f in faces])
        self.materials.extend([material] * len(faces))
        self.smooth.extend([smooth] * len(faces))

    def box(self, pos, size, material, rotation=0):
        x,y,z = pos; a,b,c = (v/2 for v in size)
        verts = []
        for u,v,w in ((-a,-b,-c),(a,-b,-c),(a,b,-c),(-a,b,-c),(-a,-b,c),(a,-b,c),(a,b,c),(-a,b,c)):
            verts.append((x+u*math.cos(rotation)-v*math.sin(rotation), y+u*math.sin(rotation)+v*math.cos(rotation), z+w))
        self.mesh(verts, [(0,3,2,1),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)], material)

    def tube(self, start, end, radius, material, segments=10, top_radius=None):
        a,b = Vector(start),Vector(end); axis=(b-a).normalized()
        u=axis.cross(Vector((0,0,1)))
        if u.length < .01: u=axis.cross(Vector((0,1,0)))
        u.normalize(); v=axis.cross(u)
        verts=[]
        for p,r in ((a,radius),(b,top_radius if top_radius is not None else radius)):
            for i in range(segments):
                verts.append(tuple(p+(u*math.cos(i*math.tau/segments)+v*math.sin(i*math.tau/segments))*r))
        self.mesh(verts, [tuple(reversed(range(segments))),tuple(range(segments,segments*2))]+[(i,(i+1)%segments,(i+1)%segments+segments,i+segments) for i in range(segments)],material,True)

    def arch(self, x,y,z, width,height, depth,material):
        r=width/2; spring=z+height-r
        polygon=[(-r,z), (r,z)]
        polygon += [(math.cos(i*math.pi/12)*r,spring+math.sin(i*math.pi/12)*r) for i in range(13)]
        n=len(polygon)
        vertices=[(x+u,y+d,v) for d in (-depth/2,depth/2) for u,v in polygon]
        self.mesh(vertices,[tuple(reversed(range(n))),tuple(range(n,n*2))]+[(i,(i+1)%n,(i+1)%n+n,i+n)for i in range(n)],material)

    def arc_trim(self,x,y,z,width,height,material):
        r=width/2; spring=z+height-r
        for i in range(12):
            a,b=i*math.pi/12,(i+1)*math.pi/12
            self.tube((x+math.cos(a)*r,y,spring+math.sin(a)*r),(x+math.cos(b)*r,y,spring+math.sin(b)*r),.14,material,4)
        for side in (-1,1): self.box((x+side*r,y,(z+spring)/2),(.28,.4,spring-z),material)

    def build(self,name):
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices,[],self.faces)
        for material in MATERIALS.values(): mesh.materials.append(material)
        keys=list(MATERIALS)
        for i,p in enumerate(mesh.polygons):
            p.material_index=keys.index(self.materials[i]); p.use_smooth=self.smooth[i]
        bm=bmesh.new(); bm.from_mesh(mesh)
        # Recalc is well-defined for closed solids. Isolated facade panes are open;
        # recalc may arbitrarily reverse them, causing backface holes in Roblox.
        # Preserve authored winding for open surfaces in the Goal5.2 library only.
        preserve_open = name in {
            'SamaraRailStation','SamaraRailStationUpper','SoyuzMuseum','KuibyshevOpera','VolgaMall',
            'NeighborhoodMall','CourtyardHistoric','CourtyardCorner','CourtyardModern',
            'DeliveryMopedBody','MopedWheel',
        }
        if preserve_open:
            pending=set(bm.faces);closed=[]
            while pending:
                component=[];stack=[pending.pop()];is_closed=True
                while stack:
                    face=stack.pop();component.append(face)
                    for edge in face.edges:
                        if len(edge.link_faces)!=2:is_closed=False
                        for neighbor in edge.link_faces:
                            if neighbor in pending:
                                pending.remove(neighbor);stack.append(neighbor)
                if is_closed:closed.extend(component)
            if closed:bmesh.ops.recalc_face_normals(bm,faces=closed)
        else:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh); bm.free(); mesh.update()
        obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj)
        return obj


def window(g,x,y,z,width=3.6,height=4.8,arched=False):
    # A true reveal: dark interior behind inset glass and projecting stone sill.
    g.box((x,y-.55,z+height/2),(width+.35,.18,height+.4),"dark")
    if arched:
        g.arch(x,y-.35,z,width,height,.12,"glass")
        g.arc_trim(x,y+.04,z,width,height,"cream")
    else:
        g.box((x,y-.32,z+height/2),(width,.1,height),"glassLight" if int(x+z)%7==0 else "glass")
        for s in (-1,1):g.box((x+s*(width/2+.12),y+.05,z+height/2),(.24,.45,height+.4),"cream")
        g.box((x,y+.05,z+height), (width+.5,.45,.24),"cream")
    g.box((x,y+.35,z-.05),(width+.9,1,.22),"cream")
    g.box((x,y-.12,z+height/2),(.16,.22,height),"cream")
    g.box((x,y-.1,z+height*.67),(width,.22,.14),"cream")

def balcony(g,x,y,z,width=5.8,glazed=False):
    g.box((x,y+1.6,z),(width,3.4,.28),"panel")
    g.box((x,y+3.1,z+1.4),(width,.18,2.6),"glass" if glazed else "panelDark")
    g.tube((x-width/2,y+3.1,z+2.8),(x+width/2,y+3.1,z+2.8),.1,"dark",6)
    for s in (-1,1):g.box((x+s*width/2,y+1.6,z+1.4),(.15,3.1,2.8),"dark")
    for i in range(5):g.box((x-width/2+.5+i*(width-1)/4,y+3.12,z+1.4),(.08,.12,2.6),"silver")

def residence(name,floors,width,depth,style):
    g=Geometry(); floor=9.3 if floors==9 else 9.7
    h=2+floors*floor; wall="brick" if style=="brick" else "panel" if style=="panel" else "plaster"
    g.box((0,0,1),(width,depth,2),"stone")
    g.box((0,0,(h+2)/2),(width,depth,h-2),wall)
    bays=8 if width>60 else 6; pitch=width/bays
    for f in range(floors):
        z=2+f*floor
        if style=="panel":g.box((0,depth/2+.03,z+.15),(width,.06,.12),"stone")
        for col in range(bays):
            x=-width/2+(col+.5)*pitch
            if f>0 or min(abs(x-width*.27),abs(x+width*.27))>4.3:
                window(g,x,depth/2+.8,z+2.5,3.9,4.7, style=="brick" and f==0)
            g.box((x,-depth/2-.08,z+4.8),(3.9,.15,4.7),"glass")
            g.box((x,-depth/2-.2,z+2.4),(4.4,.5,.2),"cream")
            if f>0 and col%3==1: balcony(g,x,depth/2,z+.4,5.7,style=="panel")
        if style=="panel":
            for col in range(bays-1):g.box((-width/2+(col+1)*pitch,depth/2+.06,z+4.5),(.09,.05,8.5),"stone")
    for x in (-width*.27,width*.27):
        g.box((x,depth/2+.1,4),(3.4,.3,6.8),"dark")
        g.box((x,depth/2+.35,4),(2.7,.1,5.9),"glass")
        g.box((x,depth/2+1.9,7.8),(7,4.5,.35),"roof")
        g.box((x,depth/2+1.7,.5),(7,4,.35),"panel")
    g.box((0,0,h+.3),(width+1.5,depth+1.5,.6),"roof")
    for x in (-width*.3,width*.25):g.box((x,-3,h+1.8),(3.5,3,3),"panelDark")
    if style=="brick":
        for row in range(13):
            for col in range(12):
                g.box((-width/2+2+col*1.1+(row%2)*.55,depth/2+.06,3+row*.45),(.95,.06,.1),"brickLight")
    return g.build(name)

def historic(name,width=50,corner=False,passage=False):
    g=Geometry(); d=30; h=34
    wall="plaster" if corner else "brick"
    if passage:
        for side in (-1,1):g.box((side*(width/4+2.5),0,h/2),((width-10)/2,d,h),wall)
        g.box((0,0,(h+12.1)/2),(10,d,h-12.1),wall)
        for i in range(16):
            x0=-5+i*10/16;x1=-5+(i+1)*10/16
            z0=7.1+math.sqrt(max(0,25-x0*x0));z1=7.1+math.sqrt(max(0,25-x1*x1))
            polygon=[(x0,z0),(x1,z1),(x1,12.1),(x0,12.1)]
            verts=[(x,y,z)for y in (-d/2,d/2)for x,z in polygon]
            g.mesh(verts,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],wall)
    else:g.box((0,0,h/2),(width,d,h),wall)
    for z in (1,10.2,21,32.7,34):
        if passage and z<12.1:
            for side in (-1,1):g.box((side*(width/4+2.8),0,z),((width-10)/2,d+1.4,.55),"cream")
        else:g.box((0,0,z),(width+1.2,d+1.4,.55 if z<32 else 1),"cream")
    for i in range(6):
        x=(i-2.5)*width/6
        if not passage or abs(x)>8:window(g,x,d/2+.8,2.0,5.2,6.3,True)
        for f in range(1,3):
            window(g,x,d/2+.8,f*10.6+2,4.5,6, f==2)
            g.box((x,d/2+.8,f*10.6+8.4),(5.8,1,.35),"cream")
    for x in (-width/2+.7,0,width/2-.7):
        if passage and x==0:continue
        g.box((x,d/2+.6,21.4),(1.1,1.4,22.8),"cream")
        g.box((x,d/2+.9,10.4),(1.9,1.6,.8),"cream")
        g.box((x,d/2+.9,32),(1.9,1.6,.8),"cream")
    g.box((0,0,35),(width+2,d+2,1.2),"roof")
    if corner:
        g.tube((width/2-3,d/2-3,1),(width/2-3,d/2-3,35),5.3,"cream",16)
        for z in (12,23,35):g.tube((width/2-3,d/2-3,z),(width/2-3,d/2-3,z+.5),5.8,"plaster",16)
        g.tube((width/2-3,d/2-3,35),(width/2-3,d/2-3,41),6,"roof",16,top_radius=.2)
    elif not passage:
        balcony(g,0,d/2+1,11.0,10)
    if passage:g.arc_trim(0,d/2+.8,0,10,12.1,"cream")
    return g.build(name)

def modern():
    g=Geometry();w,d=48,36
    for f in range(8):
        z=f*10.3; inset=3 if f>5 else 0
        g.box((0,0,z+5),(w-inset*2,d-inset*2,9.8),"cream")
        g.box((0,0,z+.4),(w+1-inset*2,d+1-inset*2,.8),"stone")
        for col in range(6):
            x=(col-2.5)*6.6
            window(g,x,d/2-inset+.5,z+1.8,4.8,6.2)
        for s in (-1,1):g.box((s*(w/2-inset+.3),0,z+4.8),(.2,d*.68,7.5),"glass")
        if f in (5,7):
            for x in (-16,15):g.box((x,d/2-2,z+10.5),(6,3,1),"olive")
    g.box((0,0,83),(43,31,1),"roof")
    g.box((12,-8,85),(12,7,3),"metal")
    g.box((0,18.45,3.8),(3.7,.25,7.4),"dark")
    g.box((0,18.65,4),(3,.12,6.5),"glass")
    g.box((0,20,8.1),(9,5,.3),"metal")
    return g.build("ModernApartments")

def commercial(name,width=44,depth=27,kind="shop"):
    g=Geometry();h=18 if kind!="mall" else 29
    g.box((0,0,.6),(width+2,depth+2,1.2),"stone")
    g.box((0,-depth/2+.5,h/2),(width,1,h),"cream")
    for side in (-1,1):g.box((side*(width/2-.5),0,h/2),(1,depth,h),"brick" if kind=="pizza" else "cream")
    g.box((0,depth/2-.35,1.6),(width,.7,2.4),"stone")
    g.box((0,depth/2-.35,h-2.5),(width,.7,5),"terracotta" if kind=="pizza" else "navy" if kind=="dealer" else "olive")
    for i in range(6):
        x=(i-2.5)*(width-4)/6
        g.box((x,depth/2-.4,7.7),((width-4)/6-.25,.14,9.5),"glass")
        g.box((x-(width-4)/12,depth/2-.15,7.8),(.2,.3,10),"dark")
    g.box((0,0,h+.3),(width+1.2,depth+1.2,.6),"roof")
    for i in (-1,1):g.box((i*width*.28,-4,h+1.7),(6,4,2.4),"metal")
    # Closed scenery has a business-specific interior rather than retail shelves
    # in an automotive showroom or classroom. Runtime adds a reused static car.
    if kind == 'dealer':
        g.box((width*.28,-5,2.6),(10,4,3.4),'wood')
        g.box((width*.28,-5,4.4),(10.4,4.3,.22),'stone')
        g.box((width*.28,-5.8,5.1),(1.8,.2,1.1),'dark')
        g.box((-width*.16,0,1.6),(17,22,.35),'dark')
    elif kind == 'school':
        g.box((0,-depth/2+1.2,8),(25,.24,7),'wood')
        g.box((0,-depth/2+1.4,8),(24.4,.12,6.4),'white')
        for x in(-12,0,12):
            for y in(-4,5):
                g.box((x,y,3),(7,3.4,.25),'wood')
                for dx in(-2.8,2.8):g.box((x+dx,y,1.8),(.18,2.8,2.5),'dark')
                g.box((x,y+3,1.9),(2,2,.18),'teal')
                g.box((x,y+3.8,3), (2,.18,2),'teal')
                for dx in(-.8,.8):g.box((x+dx,y+3,1),(.13,1.6,2),'dark')
    else:
        g.box((0,3,3.1),(width*.7,2,3.5),"wood")
    for x in (-width*.28,0,width*.28):
        if kind not in ('dealer','school'):
            for z in (3,5.2,7.4):
                g.box((x,-depth/2+3,z),(8,2,.18),"wood")
                for j in range(4):g.box((x-2.5+j*1.6,-depth/2+3,z+.65),(1,1,1.1),"terracotta" if j%2 else "olive")
        g.tube((x,depth/2-6,12),(x,depth/2-6,16),.08,"dark",6)
        g.box((x,depth/2-6,11.8),(3,2,.2),"lamp")
    door_x=width*.30
    g.box((door_x,depth/2+.35,4.8),(4.2,.18,8.6),"glass")
    for side in(-1,1):g.box((door_x+side*2.3,depth/2+.45,4.7),(.22,.5,9),"dark")
    g.box((door_x,depth/2+.5,9.3),(4.9,.5,.25),"dark")
    g.box((door_x,depth/2+1,.6),(5.4,2,.4),"stone")
    g.box((door_x,depth/2+1,10),(6,2.2,.25),"metal")
    g.tube((door_x+1.5,depth/2+.75,4),(door_x+1.5,depth/2+.75,5.3),.075,"silver",8)
    if kind=="pizza":
        for i in range(7):g.box(((i-3)*6,depth/2+2,12.4),(5.8,4,.25),"cream" if i%2 else "terracotta")
    if kind=="dealer":
        g.box((0,0,1.3),(width-4,depth-4,.25),"silver")
        for x in (-width/2+1,width/2-1):g.tube((x,depth/2+2,0),(x,depth/2+2,18),.22,"silver",10)
    if kind=="mall":
        for i in range(8):
            x=(i-3.5)*(width-6)/8
            window(g,x,depth/2+.3,19,6,6)
    return g.build(name)

def factory():
    g=Geometry();w,d=80,62
    g.box((0,0,.4),(w,d,.8),"panel")
    g.box((0,-d/2,12),(w,1,24),"brick")
    for side in (-1,1):g.box((side*w/2,0,12),(1,d,24),"brick")
    for x in (-34,-17,0,17,34):
        g.box((x,d/2,11),(1,1,22),"metal")
        g.box((x,0,23),(1,d,1),"metal")
    g.box((0,-15,25),(w+3,32,.5),"roof")
    g.box((0,16,27),(w+3,30,.5),"roof")
    g.box((0,1,26),(w,1,4),"glassLight")
    for x in (-28,-10,10,28):window(g,x,-d/2-.1,10,8,7)
    for x in (-27,27):
        g.box((x,d/2,20),(22,.6,4),"panelDark")
        g.box((x,d/2-3,5),(10,4,9),"metal")
    g.tube((-w/2-6,-20,0),(-w/2-6,-20,47),2.4,"brick",12)
    for z in (33,38,43):g.tube((-w/2-6,-20,z),(-w/2-6,-20,z+.5),2.7,"cream",12)
    return g.build("FactoryHall")

def bus_stop():
    g=Geometry()
    for x in (-9,9):
        for y in (-2.7,2.7):g.tube((x,y,0),(x,y,10),.16,"metal",8)
    g.box((0,-2.7,5),(17,.12,8),"glass")
    for s in (-1,1):g.box((s*9,0,5),(.12,5.5,8),"glass")
    for i in range(8):
        y=-3.5+i;z=10.4+1.1*math.sin(i/7*math.pi)
        g.box((0,y,z),(20,1.1,.18),"roof")
    for i in range(4):g.box((0,-1+i*.5,2.2),(14,.42,.2),"wood")
    for x in (-5,5):g.box((x,-.2,1),(.5,2,2),"metal")
    g.box((6,-2.5,6),(3,.16,3.5),"cream")
    return g.build("BusShelter")

def garages():
    g=Geometry()
    for i in (-1,0,1):
        x=i*17
        g.box((x,0,5.5),(16.5,22,11),"brick")
        g.box((x,11.15,4.7),(13,.2,9),"teal" if i==0 else "metal")
        for j in range(10):g.box((x,11.3,.5+j*.86),(12.5,.08,.06),"dark")
        g.box((x,0,11.4),(17.2,23,.5),"roof")
        g.box((x+4.3,11.4,4.4),(.6,.15,.25),"silver")
    return g.build("GarageRow")

def lamp():
    g=Geometry()
    g.tube((0,0,0),(0,0,1),.65,"stone",8,top_radius=.4)
    g.tube((0,0,1),(0,0,15),.22,"dark",10,top_radius=.14)
    for side in (-1,1):
        pts=[(0,0,13.6),(side*1.2,0,14.7),(side*2.9,0,14.6),(side*3.8,0,13.8)]
        for a,b in zip(pts,pts[1:]):g.tube(a,b,.12,"dark",6)
        g.box((side*3.8,0,13.2),(1.5,1.1,1.2),"lamp")
        g.box((side*3.8,0,14),(2,1.6,.35),"dark")
    return g.build("StreetLantern")

def sign():
    g=Geometry();g.tube((0,0,0),(0,0,9),.13,"metal",8)
    # Original sign geometry, conventional public road language, no copied artwork.
    g.box((0,.08,7.2),(3.6,.25,3.6),"navy")
    g.mesh([(-1.45,.23,5.8),(1.45,.23,5.8),(0,.23,8.65)],[(0,1,2)],"white")
    g.tube((0,.27,7.2),(0,.27,7.65),.16,"dark",8)
    g.tube((0,.27,7.25),(-.35,.27,6.6),.12,"dark",6)
    g.tube((0,.27,7.25),(.4,.27,6.65),.12,"dark",6)
    return g.build("RoadSign")

def fence():
    g=Geometry()
    for x in (-6,6):g.tube((x,0,0),(x,0,4.5),.12,"dark",8)
    for z in (1,3.4):g.box((0,0,z),(12,.15,.15),"dark")
    for i in range(9):g.box((-5+i*1.25,0,2.2),(.08,.12,3.8),"dark")
    return g.build("Railing")

def tree():
    g=Geometry();g.tube((0,0,0),(.3,0,10),.55,"trunk",9,top_radius=.17)
    for i in range(7):
        a=i*2.4;r=2.3 if i<5 else 1.1
        center=Vector((math.cos(a)*r,math.sin(a)*r,8+i*.8))
        g.tube((0,0,5),center,.2,"trunk",6,top_radius=.08)
        bm=bmesh.new();bmesh.ops.create_icosphere(bm,subdivisions=2,radius=1)
        verts=[tuple(center+Vector((v.co.x*3.2,v.co.y*2.9,v.co.z*3.9)))for v in bm.verts]
        bm.verts.ensure_lookup_table()
        faces=[tuple(v.index for v in f.verts)for f in bm.faces]
        g.mesh(verts,faces, "leafLight" if i%3==0 else "leafDark" if i%3==1 else "leaf",True);bm.free()
    return g.build("LindenTree")

def courtyard():
    g=Geometry()
    for i in range(5):g.box((0,-1+i*.45,2.2),(8,.36,.18),"wood")
    for i in range(3):g.box((0,-1.2,3+i*.5),(8,.15,.35),"wood")
    for x in (-2.8,2.8):g.tube((x,-1,0),(x,-1,4.4),.12,"dark",6);g.tube((x,.6,0),(x,.6,2.3),.12,"dark",6)
    g.box((8,0,1),(4.4,4.4,2),"stone")
    g.box((8,0,2.05),(4,4,.12),"trunk")
    for i in range(5):
        a=i*2.4;g.tube((8,0,2),(8+math.cos(a)*1.3,math.sin(a)*1.3,3),.12,"olive",5)
    g.tube((-7,0,.2),(-7,0,3.2),.9,"metal",10)
    g.tube((-7,0,3.2),(-7,0,3.4),1.05,"dark",10)
    return g.build("CourtyardSet")

def wheel(name="CarWheel",radius=1.5,width=1.2):
    g=Geometry();g.tube((-width/2,0,0),(width/2,0,0),radius,"rubber",24)
    for side in (-1,1):
        g.tube((side*(width/2+.01),0,0),(side*(width/2+.04),0,0),radius*.71,"silver",20)
        g.tube((side*(width/2+.06),0,0),(side*(width/2+.07),0,0),radius*.28,"dark",12)
        for i in range(5):
            a=i*math.tau/5
            g.tube((side*(width/2+.09),math.cos(a)*radius*.27,math.sin(a)*radius*.27),(side*(width/2+.09),math.cos(a)*radius*.62,math.sin(a)*radius*.62),.1,"dark",4)
    return g.build(name)

def car():
    g=Geometry()
    # Lofted hatchback shell, independently designed. Actual wheel arches are cut below.
    rings=[(-6.3,3.2,-.4,.65),(-5.6,3.8,-.45,1.1),(-2.5,3.8,-.45,1.4),(2.8,3.8,-.45,1.4),(5.6,3.6,-.35,1.05),(6.3,3.2,-.3,.8)]
    vertices=[]
    for y,w,b,t in rings:vertices += [(-w,y,b),(w,y,b),(w,y,t),(-w,y,t)]
    faces=[(3,2,1,0)]
    for i in range(len(rings)-1):
        for j in range(4):faces.append((i*4+j,i*4+(j+1)%4,(i+1)*4+(j+1)%4,(i+1)*4+j))
    faces.append(tuple(range((len(rings)-1)*4,len(rings)*4)))
    g.mesh(vertices,faces,"teal")
    # Cabin has sloping glass, narrow pillars and a raised roof with real silhouette.
    cabin=[(-2.8,1.3,3.25),(2.8,1.3,3.25),(2.65,-2.9,3.25),(-2.65,-2.9,3.25)]
    g.mesh([(-3.45,3.5,1.1),(3.45,3.5,1.1),(-3.35,-4.2,1.1),(3.35,-4.2,1.1)]+cabin,
           [(0,1,5,4),(2,3,6,7),(0,4,7,2),(1,3,6,5),(4,5,6,7)],"glass")
    g.box((0,-.9,3.34),(5.8,4.6,.22),"teal")
    for s in (-1,1):
        g.tube((s*3.45,3.5,1.1),(s*2.8,1.3,3.25),.12,"teal",6)
        g.tube((s*3.35,-4.2,1.1),(s*2.65,-2.9,3.25),.15,"teal",6)
        g.tube((s*3.7,-.7,1.25),(s*2.75,-.7,3.3),.14,"dark",6)
        for y in (-2.2,1.9):
            g.box((s*3.82,y,.65),(.045,3.9,.03),"dark")
            g.box((s*3.87,y-1,1.05),(.1,.65,.13),"silver")
        g.box((s*4.05,2.7,1.65),(.65,1,.4),"dark")
        g.box((s*2.5,6.31,.65),(1.5,.16,.65),"lamp")
        g.box((s*2.65,-6.31,.6),(1.6,.14,.65),"red")
    for y in (-6.3,6.3):g.box((0,y,-.1),(7.2,.3,.45),"dark")
    g.box((0,6.48,.15),(2.1,.08,.3),"dark")
    g.box((0,-6.5,.4),(2,.06,.55),"cream")
    obj=g.build("VolnaBody")
    bpy.context.view_layer.objects.active=obj;obj.select_set(True)
    # Wheel cutouts are modeled geometry; these meshes never become physical colliders.
    for y in (-4,4):
        bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=1.72,depth=12,location=(0,y,-1.15),rotation=(0,math.pi/2,0))
        cutter=bpy.context.object
        mod=obj.modifiers.new("WheelArch","BOOLEAN");mod.operation="DIFFERENCE";mod.object=cutter
        bpy.context.view_layer.objects.active=obj;bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(cutter,do_unlink=True)
    bevel=obj.modifiers.new("SoftEdges","BEVEL");bevel.width=.065;bevel.segments=2
    bpy.context.view_layer.objects.active=obj;bpy.ops.object.modifier_apply(modifier=bevel.name)
    obj.select_set(False)
    return obj

def moped():
    g=Geometry()
    g.tube((0,-2,-.7),(0,1.6,-.6),.2,"teal",10)
    g.tube((0,-1.2,-.5),(0,-.2,1.3),.18,"teal",10)
    g.tube((0,.9,-.5),(0,-.2,1.3),.16,"teal",10)
    g.box((0,0,.35),(.8,1.8,1.6),"dark")
    g.box((0,-.2,1.5),(1.35,1.85,.32),"rubber")
    g.box((0,-1.5,.85),(1.8,1.7,.15),"silver")
    for side in(-1,1):g.tube((side*.8,1.1,2.65),(side*1.3,1.1,2.65),.17,"rubber",10)
    for s in (-1,1):
        g.tube((s*.45,2,-.95),(s*.45,1.1,2.65),.12,"silver",10)
        g.tube((s*.45,-2,-.95),(s*.45,-.7,.2),.1,"silver",8)
    g.tube((-1.3,1.1,2.65),(1.3,1.1,2.65),.12,"dark",10)
    g.box((0,-1.7,1.4),(1.65,1.5,1.25),"terracotta")
    g.box((0,-1.7,2.05),(1.75,1.6,.14),"cream")
    g.box((0,2.02,1.6),(1,.15,.45),"lamp")
    g.box((0,-2.62,.9),(.8,.12,.25),"red")
    for s in (-1,1):g.box((s*.85,.1,-.1),(.8,1.4,.12),"rubber")
    return g.build("DeliveryMopedBody")


def courtyard_wing(name="CourtyardWing",timber=False):
    g=Geometry();w,d,h=(32,20,12)if timber else(46,22,21)
    wall="teal"if timber else"brick"
    g.box((0,0,1),(w,d,2),"stone")
    g.box((0,0,h/2),(w,d,h),wall)
    for z in ([2.4]if timber else[3,12.5]):
        for x in ([-10,0,10]if timber else[-17,-8,3,14]):
            if z>4 or abs(x-w*.36)>4:window(g,x,d/2+.55,z,3.8,5.1)
        g.box((0,d/2+.6,z+6.3),(w+.8,.6,.28),"cream")
    for side in(-1,1):
        g.box((side*(w/2-.5),d/2+.5,h/2),(.8,1,h),"cream")
        if timber:
            for z in range(2,12):g.box((0,d/2+.05,z),(w,.1,.05),"wood")
    g.box((w*.36,d/2+.65,3.5),(3.4,.25,6),"dark")
    g.box((w*.36,d/2+1.8,7),(6,3,.25),"roof")
    # Pitched roof and gables, independently modeled low-cost courtyard silhouette.
    g.mesh([(-w/2-1,-d/2-1,h),(w/2+1,-d/2-1,h),(-w/2-1,d/2+1,h),(w/2+1,d/2+1,h),(-w/2-1,0,h+4),(w/2+1,0,h+4)],[(0,1,5,4),(4,5,3,2),(0,4,2),(1,3,5)],"roof")
    g.box((-w*.25,-3,h+2.8),(2.2,2.2,5),"brick")
    return g.build(name)

def kiosk():
    g=Geometry();g.box((0,0,4.6),(14,10,9.2),"cream")
    for x in(-4,4):g.box((x,5.1,5.5),(4,.18,4.6),"glass");g.box((x,5.35,3.1),(4.8,1.2,.25),"wood")
    g.box((0,5.2,4),(2.8,.2,7),"teal")
    g.box((0,0,9.5),(15,11,.5),"roof")
    for i in range(7):g.box(((i-3)*2.1,6,8),(2.05,3,.22),"terracotta"if i%2 else"cream")
    return g.build("Kiosk")

def playground():
    g=Geometry();g.box((-5,0,.15),(8,7,.3),"sand"if"sand"in MATERIALS else"cream")
    for x in(-9,-1):g.box((x,0,.5),(.3,7,.8),"wood")
    for y in(-3.5,3.5):g.box((-5,y,.5),(8,.3,.8),"wood")
    for x in(3,10):
        for side in(-1,1):g.tube((x,side*3,0),(x,0,7),.15,"teal",8)
    g.tube((3,0,7),(10,0,7),.17,"teal",8)
    for x in(5,8):
        for y in(-.6,.6):g.tube((x,y,2),(x,y,6.9),.035,"metal",5)
        g.box((x,0,2),(1.9,1.8,.2),"wood")
    g.box((0,7,4),(4,4,.3),"terracotta")
    for x in(-1.7,1.7):g.tube((x,5.3,0),(x,5.3,6),.15,"teal",7)
    g.mesh([(-1.7,8.5,4),(1.7,8.5,4),(-1.7,15,.5),(1.7,15,.5)],[(0,1,3,2)],"silver")
    for z in range(1,5):g.box((0,4.8,z),(3.2,.8,.15),"wood")
    return g.build("Playground")

def waste_shelter():
    g=Geometry()
    for x in(-3,0,3):
        g.box((x,0,1.3),(2.4,2.8,2.6),"olive")
        g.box((x,0,2.7),(2.55,2.95,.2),"dark")
        for side in(-1,1):g.tube((x+side,1.25,.2),(x+side,1.25,.6),.3,"rubber",8)
    for x in(-5.2,5.2):g.box((x,0,2),(.3,4.8,4),"wood")
    g.box((0,-2.5,2),(10.5,.3,4),"wood")
    g.box((0,-.3,4.6),(11,5.6,.25),"roof")
    return g.build("WasteShelter")

def bush_cluster():
    g=Geometry()
    for x,y in((-2,0),(0,.7),(2,0)):
        bm=bmesh.new();bmesh.ops.create_icosphere(bm,subdivisions=1,radius=1)
        verts=[(x+v.co.x*2,y+v.co.y*1.6,1.2+v.co.z*1.2)for v in bm.verts]
        bm.verts.ensure_lookup_table();g.mesh(verts,[tuple(v.index for v in f.verts)for f in bm.faces],"leaf",True);bm.free()
    return g.build("BushCluster")

def traffic_mast():
    g=Geometry();g.tube((0,0,0),(0,0,12.5),.17,"metal",10)
    g.box((0,.05,10.5),(1.7,.9,4.4),"dark")
    for z in(9.2,10.5,11.8):
        g.tube((0,.53,z),(0,.57,z),.53,"dark",16)
        g.box((0,.82,z+.54),(1.45,1,.15),"dark")
    return g.build("TrafficMast")


sys.path.insert(0, str(ROOT / "scripts"))
from asset_library.landmarks import station, soyuz, theatre
from asset_library.urban import mall, courtyard_house
from asset_library.scooter import scooter, scooter_wheel

objects=[] if "--quality-only" in sys.argv else [residence("Khrushchev5",5,68,30,"plaster"),residence("Panel9",9,56,34,"panel"),
         residence("BrickHouse",5,62,32,"brick"), modern(),historic("MerchantHouse"),historic("PostCorner",56,True),
         commercial("Grocery"),commercial("Pizzeria",46,28,"pizza"),commercial("ShoppingHouse",70,38,"mall"),
         commercial("CarShowroom",64,36,"dealer"),commercial("DrivingSchool",45,28,"school"),commercial("BankBranch",44,30,"dealer"),
         factory(),bus_stop(),garages(),lamp(),sign(),fence(),tree(),courtyard(),car(),wheel(),scooter(Geometry),scooter_wheel(Geometry),courtyard_wing(),courtyard_wing("TimberHouse",True),commercial("Pharmacy",32,22),commercial("Bakery",28,22,"pizza"),kiosk(),playground(),waste_shelter(),bush_cluster(),traffic_mast(),historic("MerchantPassage",50,False,True),station(Geometry),soyuz(Geometry),theatre(Geometry,window),mall(Geometry),mall(Geometry,True),*[courtyard_house(Geometry,window,balcony,kind) for kind in ("Historic","Corner","Modern")]]

from asset_library.production_commercial import build as build_commercial
from asset_library.quality_materials import build_atlas, unwrap, MAPPING
from asset_library.production_legacy_vehicles import build_vehicles
from asset_library.production_vehicles import build as build_production_vehicles
from asset_library.production_transit import build as build_production_transit
from asset_library.production_landmark_parts import build as build_landmarks
from asset_library.production_malls import build as build_malls
from asset_library.production_housing import build as build_housing
from asset_library.production_institutions import build as build_institutions
from asset_library.production_small_vehicles import build_street as build_street_vehicles
from asset_library.production_city_props import build as build_city_props, NAMES as CITY_PROP_NAMES
from asset_library.production_dormant_props import build as build_dormant, NAMES as DORMANT_NAMES
replaced_names = {'VolnaBody', 'CarWheel', 'DeliveryMopedBody', 'MopedWheel', 'SamaraRailStation', 'VolgaMall', 'NeighborhoodMall','CourtyardSet','Kiosk','SoyuzMuseum','KuibyshevOpera', 'CarShowroom', 'DrivingSchool', 'BankBranch', 'FactoryHall'}
replaced_names.update(CITY_PROP_NAMES)
replaced_names.update(DORMANT_NAMES)
for old in list(objects):
    if old.name in replaced_names:
        objects.remove(old)
        bpy.data.objects.remove(old, do_unlink=True)
quality_objects = build_commercial(Geometry, window, balcony, MATERIALS) + build_vehicles(Geometry) + build_landmarks(Geometry, window) + build_malls(Geometry, ROOT) + build_housing(Geometry) + build_institutions(Geometry) + build_street_vehicles(Geometry) + build_city_props(Geometry) + build_dormant(Geometry) + build_production_vehicles(Geometry) + build_production_transit(Geometry)
MAPPING['floorTile'] = 6
quality_atlas = build_atlas(ROOT, MATERIALS)
for quality_object in quality_objects:
    unwrap(quality_object, quality_atlas)
objects.extend(quality_objects)

manifest={"generator":"scripts/generate_visual_assets.py","blender":bpy.app.version_string,"units":"1 Blender unit = 1 stud = 0.28 metres; front +Y; Roblox x,z,-y", "assets":[]}

def vector(v):return (v.x,v.z,-v.y)
def packed_group(name,index,vertices,normals,faces,palette,category,uvs=None,face_uvs=None,opacity=None,tint_group=None,texture_name=None):
    raw_v=b"".join(struct.pack("<hhh",*(round(n*100)for n in v))for v in vertices)
    raw_n=b"".join(struct.pack("<hhh",*(round(n*32767)for n in v))for v in normals)
    raw_f=b"".join(struct.pack("<HHHHHHB",*f)for f in faces)
    mins=[min(v[k]for v in vertices)for k in range(3)];maxs=[max(v[k]for v in vertices)for k in range(3)]
    record={"Name":name+"_"+str(index),"Material":category,"Center":[round((a+b)/2,4)for a,b in zip(mins,maxs)],"Size":[round(b-a,4)for a,b in zip(mins,maxs)],"VertexCount":len(vertices),"NormalCount":len(normals),"FaceCount":len(faces),"Palette":palette,"Vertices":base64.b64encode(raw_v).decode(),"Normals":base64.b64encode(raw_n).decode(),"Faces":base64.b64encode(raw_f).decode()}
    if tint_group:
        record['TintGroup']=tint_group
    if opacity is not None:
        record.update(Transparency=opacity,Reflectance=.22)
    if uvs is not None:
        record.update(Texture=texture_name or "SamaraSurfaceAtlas", UVEncoding="Float32", UVCount=len(uvs),
                      UVs=base64.b64encode(b"".join(struct.pack("<ff", *uv) for uv in uvs)).decode(),
                      FaceUVs=base64.b64encode(b"".join(struct.pack("<HHH", *f) for f in face_uvs)).decode())
    return record

for obj in objects:
    # Export actual evaluated Blender geometry, including Boolean wheel arches and bevels.
    mesh=obj.data;mesh.calc_loop_triangles()
    groups={}
    for tri in mesh.loop_triangles:
        material=mesh.materials[tri.material_index]
        textured = bool(obj.get('SurfaceAtlas')) and 'atlas_slot' in material
        opacity = .05 if obj.name in {'SamaraRailStation', 'SamaraRailStationUpper'} and material.name.startswith('stationBlue') else None
        groups.setdefault((material["roblox_material"], textured, opacity, material.get("tint_group"), material.get("texture_name")),[]).append(tri)
    records=[]
    for (category,textured,opacity,tint_group,texture_name),triangles in groups.items():
        for offset in range(0,len(triangles),5000):
            vertices=[];normals=[];faces=[];colors=[];vi={};ni={};ci={}
            uvs=[];face_uvs=[];ui={}
            for tri in triangles[offset:offset+5000]:
                ids=[];nids=[];uids=[]
                for vertex_index,loop_index in zip(tri.vertices,tri.loops):
                    v=tuple(round(n,2)for n in vector(mesh.vertices[vertex_index].co))
                    normal=mesh.corner_normals[loop_index].vector if mesh.polygons[tri.polygon_index].use_smooth else tri.normal
                    n=tuple(round(k,4)for k in vector(normal.normalized()))
                    if v not in vi:vi[v]=len(vertices);vertices.append(v)
                    if n not in ni:ni[n]=len(normals);normals.append(n)
                    ids.append(vi[v]);nids.append(ni[n])
                    if textured:
                        # Blender image origin is bottom-left; engine UV origin is top-left.
                        uv=mesh.uv_layers.active.data[loop_index].uv
                        key=(round(uv.x,5),round(1-uv.y,5))
                        if key not in ui:ui[key]=len(uvs);uvs.append(key)
                        uids.append(ui[key])
                mat=mesh.materials[tri.material_index];rgb=(1,1,1) if textured else tuple(round(c,4)for c in mat["srgb"])
                if rgb not in ci:ci[rgb]=len(colors);colors.append(rgb)
                # Quantized degenerates are dropped, never imported as zero-area faces.
                a,b,c=(Vector(vertices[i])for i in ids)
                if (b-a).cross(c-a).length>.00001:
                    faces.append((*ids,*nids,ci[rgb]))
                    if textured:face_uvs.append(tuple(uids))
            records.append(packed_group(obj.name,len(records)+1,vertices,normals,faces,colors,category,uvs if textured else None,face_uvs if textured else None,opacity,tint_group,texture_name))
    folder=DATA/obj.name;folder.mkdir(exist_ok=True)
    for stale in folder.glob("Chunk*.luau"):
        if int(stale.stem[5:])>len(records):stale.unlink()
    children=[]
    for i,record in enumerate(records):
        module="Chunk"+str(i+1);children.append(module)
        body=json.dumps(record,separators=(",",":"))
        (folder/(module+".luau")).write_text('--!strict\n\n-- Generated from original Blender geometry; regenerate, do not edit.\nreturn game:GetService("HttpService"):JSONDecode([==['+body+']==])\n')
    (folder/"init.luau").write_text('--!strict\n\nreturn {\n'+''.join('\trequire(script.'+child+'),\n'for child in children)+'}\n')
    (EXPORT/(obj.name+".mesh.json")).write_text(json.dumps(records,separators=(",",":")))
    bpy.ops.object.select_all(action="DESELECT");obj.select_set(True);bpy.context.view_layer.objects.active=obj
    bpy.ops.export_scene.gltf(filepath=str(EXPORT/(obj.name+".glb")),use_selection=True,export_format='GLB',export_animations=False,export_texcoords=True,export_normals=True)
    manifest["assets"].append({"name":obj.name,"vertices":len(mesh.vertices),"triangles":sum(r["FaceCount"]for r in records),"meshParts":len(records),"geometrySha256":hashlib.sha256((EXPORT/(obj.name+".mesh.json")).read_bytes()).hexdigest(),"bounds":[list(min(v.co[k]for v in mesh.vertices)for k in range(3)),list(max(v.co[k]for v in mesh.vertices)for k in range(3))]})

if '--quality-only' in sys.argv:
    previous=json.loads((EXPORT/'manifest.json').read_text())
    refreshed={a['name'] for a in manifest['assets']}
    manifest['assets']=[a for a in previous['assets'] if a['name'] not in refreshed]+manifest['assets']
(EXPORT/"manifest.json").write_text(json.dumps(manifest,indent=2))
# Keep a navigable, editable source scene with separate named objects/materials.
for i,obj in enumerate(objects):obj.location=((i%6-2.5)*260,(i//6-(math.ceil(len(objects)/6)-1)/2)*260,0)
world=bpy.context.scene.world or bpy.data.worlds.new("StudioWorld");bpy.context.scene.world=world
world.use_nodes=True;world.node_tree.nodes['Background'].inputs[0].default_value=(.3,.38,.46,1)
g=Geometry();g.box((0,0,-1),(1800,1800,1),"cream");g.build("PreviewGround")
bpy.ops.object.light_add(type='SUN',location=(0,0,400));sun=bpy.context.object;sun.rotation_euler=(.5,-.4,-.5);sun.data.energy=3;sun.data.angle=.12
bpy.ops.object.camera_add(location=(900,1450,1200));camera=bpy.context.object
camera.rotation_euler=(Vector((0,0,25))-camera.location).to_track_quat('-Z','Y').to_euler();camera.data.type='ORTHO';camera.data.ortho_scale=1850
camera.data.clip_end=5000
scene=bpy.context.scene;scene.camera=camera;scene.render.engine='CYCLES';scene.cycles.samples=24
scene.render.resolution_x,scene.render.resolution_y,scene.render.resolution_percentage=1800,1300,100
scene.render.image_settings.file_format='PNG';scene.render.filepath=str(ROOT/'assets/previews/library.png')
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/('assets/blender/QualityCommercial.blend' if '--quality-only' in sys.argv else 'assets/blender/SamaraLibrary.blend')),compress=True)
if '--no-render' not in sys.argv:bpy.ops.render.render(write_still=True)
print('VISUAL_LIBRARY_COMPLETE',len(objects),sum(a['triangles']for a in manifest['assets']))

# Canonical generated sources must already satisfy the repository formatter.
import subprocess, shutil
formatter = ROOT/".tools/bin/stylua"
subprocess.run([str(formatter) if formatter.exists() else shutil.which("stylua"),str(DATA),str(ROOT/"src/server/world/textures"),str(ROOT/"src/server/world/RetailLayout.luau")],check=True)
