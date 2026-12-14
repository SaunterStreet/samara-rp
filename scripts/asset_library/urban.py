"""Original reusable urban architecture. No downloaded meshes, facade photos or logos."""
import math
from asset_library.landmarks import curtain


def mall(Geometry, small=False):
    g=Geometry();w,d,h=(96,48,23) if small else (136,76,42)
    # Hollow architectural envelope; future interiors fit within a clear floor plate.
    g.box((0,0,.7),(w,d,1.4),'stone')
    g.box((0,-d/2+1,h/2),(w,2,h),'panelDark')
    for side in(-1,1):g.box((side*(w/2-1),0,h/2),(2,d,h),'ivoryStone')
    g.box((0,0,h),(w+1.4,d+1.4,.9),'roof')
    # Wrap retail glazing and articulated cladding around both returns.
    for side in(-1,1):
        x=side*(w/2+.08)
        a,b=((x,-d/2+2),(x,d/2-1)) if side==1 else ((x,d/2-1),(x,-d/2+2))
        curtain(g,a,b,1,h*.46,7,2)
        for i in range(8):
            y=-d/2+3+i*(d-6)/7
            g.box((side*(w/2+.4),y,h*.74),(.8,1.2,h*.4),'teal' if small else 'panelDark')
        for z in(h*.48,h*.97):g.box((x,0,z),(1.1,d+.5,.55),'silver')
    # Offset atrium, projecting glass vestibule and curved architectural feature.
    atrium=-w*.18 if not small else w*.2
    curtain(g,(w/2-2,d/2),(-w/2+2,d/2),1,h-5,16 if not small else 12,4 if not small else 2)
    for x in range(-int(w/2)+4,int(w/2),8):
        if abs(x-atrium)>13:g.box((x,d/2+.4,h*.65),(1.1,1.3,h*.62),'terracotta' if small else 'silver')
    g.box((0,d/2+.9,h-3),(w+2,2,5),'teal' if small else 'navy')
    for x in(atrium-10,atrium+10):g.tube((x,d/2+7,.5),(x,d/2+7,10),.24,'silver',8)
    g.box((atrium,d/2+4.4,10.3),(27,13,.6),'silver')
    for x in(atrium-6,atrium,atrium+6):
        g.box((x,d/2+1.1,4.5),(5.5,.25,8),'glassLight')
        g.box((x,d/2+1.4,4.5),(.15,.22,8.3),'silver')
    if not small:
        # Glazed corner lantern rises above the roof; asymmetry differentiates the two malls.
        for i in range(12):
            a=i*math.pi/24;b=(i+1)*math.pi/24
            ax,ay=w/2-24+24*math.cos(a),d/2-24+24*math.sin(a)
            bx,by=w/2-24+24*math.cos(b),d/2-24+24*math.sin(b)
            curtain(g,(ax,ay),(bx,by),h-6,h+9,1,3)
        g.box((w/2-12,d/2-12,h+9),(25,25,.7),'silver')
        # Service side and rooftop HVAC, no unexplained floating boxes.
        for x in(-40,0,38):
            g.box((x,-10,h+2),(12,8,4),'metal')
            for i in range(5):g.box((x-4+i*2,-5.8,h+2),(.5,.2,2.5),'dark')
        for x in(-40,-20,20,40):g.box((x,-d/2-1,6),(9,.25,10),'dark')
    else:
        for x in(-30,0,30):
            g.box((x,d/2+3,9),(20,5,.35),'terracotta')
            for side in(-1,1):g.tube((x+side*9,d/2,10),(x+side*9,d/2+5,9),.08,'dark',5)
        # Raised central shop hall gives the local mall a different roof silhouette.
        g.box((0,-3,h+3),(32,d*.65,6),'teal')
        g.mesh([(-18,-20,h+6),(18,-20,h+6),(18,14,h+6),(-18,14,h+6),(0,-20,h+10),(0,14,h+10)],[(0,1,4),(2,3,5),(0,4,5,3),(1,2,5,4)],'roof')
        curtain(g,(15,14),(-15,14),h+.5,h+5.5,6,1)
    return g.build('NeighborhoodMall' if small else 'VolgaMall')


def courtyard_house(Geometry, window, balcony, kind):
    g=Geometry();historic=kind=='Historic';corner=kind=='Corner'
    w,d,floors=(62,28,3) if historic else (64,29,5)
    h=3+floors*8.8
    wall='warm' if historic else 'brickLight' if corner else 'plaster'
    g.box((0,0,1.4),(w,d,2.8),'stone')
    g.box((0,0,(h+2.8)/2),(w,d,h-2.8),wall)
    for facing in(-1,1):
        # Both street and yard elevations are detailed; balconies face the shared yard.
        face=Geometry()
        for row in range(floors):
            for col in range(8):
                x=-w/2+(col+.5)*w/8
                if row==0 and col in(2,5):continue
                window(face,x,d/2+.7,4+row*8.8,3.8,4.6,historic and row==0)
                if row>0 and facing==1 and col in(1,4,6):balcony(face,x,d/2,3+row*8.8,5.6,kind=='Modern')
        for x in(-w*.19,w*.19):
            face.box((x,d/2+.2,4.4),(3.6,.4,6.2),'dark')
            face.box((x,d/2+.5,4.4),(2.9,.2,5.5),'glass')
            face.box((x,d/2+1.9,7.8),(7,4.7,.35),'roof')
            face.box((x,d/2+1.5,1.4),(7,4,1.5),'stone')
        # Rotate an authored elevation, not a scaled decal.
        g.mesh([(x*facing,y*facing,z)for x,y,z in face.vertices],face.faces,wall)
        g.materials[-len(face.faces):]=face.materials;g.smooth[-len(face.faces):]=face.smooth
    for side in(-1,1):
        for row in range(floors):
            for y in(-7,6):
                g.box((side*(w/2+.03),y,6+row*8.8),(.12,3.2,4.2),'glass')
                for dy in(-1.8,1.8):g.box((side*(w/2+.15),y+dy,6+row*8.8),(.35,.25,4.8),'cream')
    for z in(3,h-.7):g.box((0,0,z),(w+.7,d+.7,.7),'cream')
    if historic:
        # Hipped roof with dormers and brick chimney stacks.
        g.mesh([(-33,-15,h),(33,-15,h),(33,15,h),(-33,15,h),(-23,0,h+8),(23,0,h+8)],[(0,1,5,4),(1,2,5),(2,3,4,5),(3,0,4)],'roof')
        for x in(-18,18):
            g.box((x,6,h+3),(5,6,5),'warm');g.box((x,9.1,h+3),(3,.2,2.7),'glass')
            g.mesh([(x-3,3,h+5.6),(x+3,3,h+5.6),(x+3,10,h+5.6),(x-3,10,h+5.6),(x,6,h+8)],[(0,1,4),(1,2,4),(2,3,4),(3,0,4)],'roof')
        for x in(-24,24):g.box((x,-4,h+6),(2.4,2.4,8),'brick')
    else:
        # Stepped parapet, staircase lantern and roof drainage details.
        g.box((0,0,h+.3),(w+1,d+1,.7),'roof')
        for y in(-d/2,d/2):g.box((0,y,h+1),(w+.8,.35,1.7),wall)
        g.box((-14,-3,h+2.6),(8,7,4.5),wall)
        g.box((-14,-3,h+5),(9,8,.5),'roof')
        for x in(-30,30):g.tube((x,d/2+.5,3),(x,d/2+.5,h),.12,'metal',6)
        if corner:
            g.box((25,7,h+2),(12,13,4),'brickLight')
            g.mesh([(18,0,h+4),(32,0,h+4),(32,14,h+4),(18,14,h+4),(25,7,h+11)],[(0,1,4),(1,2,4),(2,3,4),(3,0,4),(3,2,1,0)],'roof')
            g.box((25,13.6,h+2),(5,.2,2.5),'glass')
    return g.build('Courtyard'+kind)
