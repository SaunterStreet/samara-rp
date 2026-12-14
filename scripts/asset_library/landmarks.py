"""Original landmark geometry, authored from photographic proportions, never imported meshes.
Blender +Y is the public facade; +Z is up. All dimensions are game-scale studs.
"""
import math
from mathutils import Vector


def rectbeam(g, start, end, width, depth, normal):
    a, b = Vector(start), Vector(end)
    axis = (b-a).normalized()
    n = Vector(normal).normalized()
    s = axis.cross(n).normalized()
    vertices = [tuple(p+s*u*width/2+n*v*depth/2) for p in (a,b)
                for u,v in ((-1,-1),(1,-1),(1,1),(-1,1))]
    g.mesh(vertices,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],'silver')


def curtain(g, a, b, bottom, top, columns, floors):
    """A framed curtain wall on an arbitrary horizontal edge, not a pasted facade texture."""
    ax, ay = a; bx, by = b
    dx, dy = bx-ax, by-ay
    length = math.hypot(dx, dy)
    nx, ny = dy/length, -dx/length
    for col in range(columns):
        for row in range(floors):
            u0, u1 = (col+.005)/columns, (col+.995)/columns
            z0 = bottom+(top-bottom)*(row+.005)/floors
            z1 = bottom+(top-bottom)*(row+.995)/floors
            material = 'stationBlueLight' if (col+row*3)%11==0 else 'stationBlue'
            g.mesh([(ax+dx*u0,ay+dy*u0,z0),(ax+dx*u1,ay+dy*u1,z0),
                    (ax+dx*u1,ay+dy*u1,z1),(ax+dx*u0,ay+dy*u0,z1)],[(0,1,2,3)],material)
    for col in range(columns+1):
        x,y=ax+dx*col/columns+nx*.18,ay+dy*col/columns+ny*.18
        rectbeam(g,(x,y,bottom),(x,y,top),.26,.30,(nx,ny,0))
    for row in range(floors+1):
        z=bottom+(top-bottom)*row/floors
        rectbeam(g,(ax+nx*.12,ay+ny*.12,z),(bx+nx*.12,by+ny*.12,z),.24,.20,(nx,ny,0))


def sloped_curtain(g,a,b,bottom,top_a,top_b,columns,floors):
    ax,ay=a;bx,by=b
    length=math.hypot(bx-ax,by-ay);nx,ny=(by-ay)/length,-(bx-ax)/length
    for col in range(columns):
        u0,u1=col/columns,(col+1)/columns
        aa=(ax+(bx-ax)*u0,ay+(by-ay)*u0)
        bb=(ax+(bx-ax)*u1,ay+(by-ay)*u1)
        top0=top_a+(top_b-top_a)*u0;top1=top_a+(top_b-top_a)*u1
        for row in range(floors):
            low0=bottom+(top0-bottom)*row/floors;low1=bottom+(top1-bottom)*row/floors
            hi0=bottom+(top0-bottom)*(row+1)/floors;hi1=bottom+(top1-bottom)*(row+1)/floors
            g.mesh([(aa[0],aa[1],low0),(bb[0],bb[1],low1),(bb[0],bb[1],hi1),(aa[0],aa[1],hi0)],[(0,1,2,3)],'stationBlue')
            rectbeam(g,(aa[0]+nx*.12,aa[1]+ny*.12,low0),(bb[0]+nx*.12,bb[1]+ny*.12,low1),.24,.20,(nx,ny,0))
        rectbeam(g,(aa[0]+nx*.18,aa[1]+ny*.18,bottom),(aa[0]+nx*.18,aa[1]+ny*.18,top0),.26,.30,(nx,ny,0))
    rectbeam(g,(bx+nx*.18,by+ny*.18,bottom),(bx+nx*.18,by+ny*.18,top_b),.26,.30,(nx,ny,0))


def ring_shell(g, center, profile, segments, material):
    """Closed lathed silhouette with radial normals; profile contains (height,radius)."""
    cx,cy=center
    vertices=[(cx+math.cos(i*math.tau/segments)*r,cy+math.sin(i*math.tau/segments)*r,z)
              for z,r in profile for i in range(segments)]
    faces=[]
    for j in range(len(profile)-1):
        for i in range(segments):
            k=(i+1)%segments
            faces.append((j*segments+i,j*segments+k,(j+1)*segments+k,(j+1)*segments+i))
    faces += [tuple(reversed(range(segments))),tuple(range((len(profile)-1)*segments,len(profile)*segments))]
    g.mesh(vertices,faces,material,True)


def station(Geometry, quality=False):
    g=Geometry()
    # Stepped, oblique volumes beneath a round tower: the defining station silhouette.
    footprint=[(-48,-29),(30,-42),(67,-5),(49,39),(-29,47)]
    heights=[88,86,92,100,118]
    for i,a in enumerate(footprint):
        j=(i+1)%len(footprint);b=footprint[j]
        sloped_curtain(g,a,b,13 if quality else 3,heights[i],heights[j],7,11 if quality else 12)
    g.mesh([(x,y,heights[i]+.2)for i,(x,y)in enumerate(footprint)],[tuple(range(len(footprint)))],'silver')
    g.box((4,0,46 if quality else 41),(68,44,68 if quality else 78),'stationCore')
    g.box((0,0,.11 if quality else 1.2),(150,100,.22 if quality else 2.4),'stone')
    if quality:
        # The original tower is supported by a continuous ground concourse.
        # Its front wall is interrupted where the accessible lobby joins it.
        g.box((4,0,6.1),(68,44,11.8),'stationCore')
        lower_edges=[((-48,-29),(30,-42)),((30,-42),(67,-5)),
                     ((67,-5),(49,39)),((49,39),(25,41.461538)),
                     ((-31,39),(-48,-29))]
        for a,b in lower_edges:
            length=math.dist(a,b)
            g.box(((a[0]+b[0])/2,(a[1]+b[1])/2,1.5),(length,.8,2.6),'ivoryStone',math.atan2(b[1]-a[1],b[0]-a[0]))
            curtain(g,a,b,2.8,13,max(2,math.ceil(length/9)),1)

    # Rear/lateral wings have their own lower roof line and three-dimensional glazing.
    for side in (-1,1):
        x=side*78
        w,d=48,42
        g.box((x,-8,15),(w-.6,d-.6,28),'stationCore')
        for a,b in [((x+w/2,13),(x-w/2,13)),((x+w/2,-29),(x+w/2,13)),((x-w/2,13),(x-w/2,-29))]:
            curtain(g,a,b,3,29,6,4)
        g.mesh([(x-w/2-2,-31,29),(x+w/2+2,-31,29),(x+w/2+2,16,29),
                (x-w/2-2,16,29),(x,0,39)],[(0,1,4),(1,2,4),(2,3,4),(3,0,4)],'stationBlueLight')
        for y in(-31,16):g.tube((x-w/2-2,y,29),(x,y,39),.22,'silver',6);g.tube((x,y,39),(x+w/2+2,y,29),.22,'silver',6)
    # Upper cylindrical observation/hotel volume, framed blue glazing and dome.
    cx,cy=16,-10
    ring_shell(g,(cx,cy),[(77,26.6),(149,26.6)],32,'stationCore')
    for i in range(32):
        a=i*math.tau/32;b=(i+1)*math.tau/32
        curtain(g,(cx+27*math.cos(a),cy+27*math.sin(a)),(cx+27*math.cos(b),cy+27*math.sin(b)),79,150,1,9)
    ring_shell(g,(cx,cy),[(148,27.8),(151,27.8)],32,'dark')
    profile=[(152+(16 if quality else 22)*math.sin(t*math.pi/16),27*math.cos(t*math.pi/16))for t in range(9)]
    ring_shell(g,(cx,cy),profile,32,'stationBlue')
    for i in range(16):
        a=i*math.tau/16
        for j in range(len(profile)-1):
            z,r=profile[j];zz,rr=profile[j+1]
            g.tube((cx+r*math.cos(a),cy+r*math.sin(a),z),(cx+rr*math.cos(a),cy+rr*math.sin(a),zz),.09,'silver',4)
    for j in (1,3,5,7):
        z,r=profile[j]
        for i in range(32):
            a=i*math.tau/32;b=(i+1)*math.tau/32
            g.tube((cx+r*math.cos(a),cy+r*math.sin(a),z),(cx+r*math.cos(b),cy+r*math.sin(b),z),.09,'silver',4)
    # Slender trussed mast, without corporate marks or copied signage.
    mast_base, mast_height, tip = (168,14,188) if quality else (174,26,216)
    for i in range(4):
        a=i*math.tau/4
        g.tube((cx+3*math.cos(a),cy+3*math.sin(a),mast_base),(cx,cy,mast_base+mast_height),.12,'silver',5)
        for level in range(4):
            z=mast_base+level*mast_height/4;r=3*(1-level/4);rr=3*(1-(level+1)/4)
            b=(i+1)*math.tau/4
            g.tube((cx+r*math.cos(a),cy+r*math.sin(a),z),(cx+rr*math.cos(b),cy+rr*math.sin(b),z+mast_height/4),.055,'silver',4)
    g.tube((cx,cy,mast_base+mast_height-2),(cx,cy,tip),.085,'silver',8,top_radius=.035)
    g.tube((cx,cy,tip-.3),(cx,cy,tip+.2),.22,'warmMetal',8)
    # Clock and stacked semicircular balconies on the front's oblique edge.
    for z in (32,44,56):
        ring_shell(g,(44,40),[(z,5),(z+.45,5)],20,'silver')
        for i in range(12):
            a=i*math.pi/11
            g.tube((44+5*math.cos(a),40+5*math.sin(a),z),(44+5*math.cos(a),40+5*math.sin(a),z+3),.08,'silver',4)
    g.tube((44,44,67),(44,44.35,67),4.4,'ivoryStone',32)
    g.tube((44,44.36,67),(44,44.52,67),3.9,'clockFace',32)
    for i in range(12):
        a=i*math.tau/12
        g.tube((44+3.2*math.sin(a),44.6,67+3.2*math.cos(a)),(44+3.65*math.sin(a),44.6,67+3.65*math.cos(a)),.09,'dark',4)
    g.tube((44,44.7,67),(44,44.7,69.8),.12,'dark',5)
    g.tube((44,44.7,67),(46,44.7,66),.14,'dark',5)
    # Deep arched truss canopy with three cross frames, bracing and glass roof panels.
    for y in (47,62,77):
        for i in range(12):
            x=-35+i*5.5;xx=x+5.5
            z=14+16*(1-(x/35)**2);zz=14+16*(1-(xx/35)**2)
            g.tube((x,y,z),(xx,y,zz),.2,'silver',6)
            g.tube((x,y,z-1.3),(xx,y,zz-1.3),.13,'silver',5)
            g.tube((x,y,z),(xx,y,zz-1.3),.09,'silver',4)
            if y<77:
                g.mesh([(x,y,z+.15),(xx,y,zz+.15),(xx,y+15,zz+.15),(x,y+15,z+.15)],[(0,1,2,3)],'stationBlueLight')
                g.tube((x,y,z),(x,y+15,z),.11,'silver',5)
        for x in(-35,31):g.tube((x,y,1),(x,y,14),.35,'silver',8)
    if quality:
        from asset_library.quality_landmarks import station_lobby
        station_lobby(g, Geometry)
    else:
        # Recessed entry, broad ramp and slender railings; entrance remains separate from traffic.
        g.box((-3,46,7),(44,.3,12),'stationBlueDark')
        for x in(-19,-11,-3,5,13):g.box((x,46.3,7),(.16,.3,12),'silver')
        g.box((-3,63,.8),(60,39,1.6),'ivoryStone')
        for x in(-30,24):
            g.tube((x,46,4),(x,82,3),.1,'silver',6)
            for y in(48,60,72,81):g.tube((x,y,1),(x,y,3.5),.1,'silver',6)
    # Roof fin gives a distinct rear silhouette rather than a blank rectangular back.
    g.mesh([(-18,-24,80),(-18,-24,113),(-18,9,83),(-17.3,-24,80),(-17.3,-24,113),(-17.3,9,83)],[(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)],'silver')
    return g.build('SamaraRailStation')


def soyuz(Geometry):
    g=Geometry()
    # Original simplified museum volume and display support; no launch functionality.
    g.box((0,-14,6),(60,39,12),'ivoryStone')
    g.box((0,-14,12.6),(64,42,1.2),'silver')
    curtain(g,(28,6),(-28,6),1,11,9,2)
    # A glazed sloping museum wing echoes the recognizable monument setting.
    g.mesh([(-30,-27,0),(-54,-27,0),(-54,7,0),(-30,7,0),(-30,-27,23),(-30,7,23)],[(4,1,0),(4,5,2,1),(5,3,2),(3,5,4,0),(0,1,2,3)],'ivoryStone')
    for i in range(6):
        y=-25+i*5.8
        g.tube((-53,y,.7),(-30,y,23),.16,'silver',5)
    g.mesh([(-53.8,-26,.4),(-53.8,6,.4),(-30,6,22.8),(-30,-26,22.8)],[(3,2,1,0)],'stationBlue')
    g.box((0,18,1),(44,22,2),'ivoryStone')
    # Central core, orange equipment sections, fairing and pointed upper stage.
    ring_shell(g,(0,10),[(15,4.2),(18,4.2),(23,3.1),(78,3.1),(84,2.4),(106,2.4),(111,2.9),(114,3.4),(126,3.4),(129,2.7),(131,1.2),(135,.12)],24,'rocketWhite')
    ring_shell(g,(0,10),[(15,4.25),(20,4.25),(24,3.15)],24,'rocketOrange')
    ring_shell(g,(0,10),[(106,2.46),(110,2.46)],24,'rocketOrange')
    ring_shell(g,(0,10),[(125,3.46),(128,3.46),(130,2.2)],24,'rocketOrange')
    for z in(27,45,63,80,94,119):ring_shell(g,(0,10),[(z,3.15 if z<80 else 2.46),(z+.18,3.15 if z<80 else 2.46)],24,'silver')
    for side in range(4):
        a=side*math.tau/4;cx,cy=math.cos(a)*5.8,10+math.sin(a)*5.8
        ring_shell(g,(cx,cy),[(15,3.1),(22,3.1),(26,3.5),(62,2),(78,.18)],20,'rocketWhite')
        ring_shell(g,(cx,cy),[(15,3.15),(24,3.5),(28,3.5)],20,'rocketOrange')
        # Four nozzles per booster and a visible fin on its outside.
        for i in range(4):
            b=i*math.tau/4;xx,yy=cx+math.cos(b)*1.3,cy+math.sin(b)*1.3
            g.tube((xx,yy,13.7),(xx,yy,16),.75,'dark',10,top_radius=.42)
        ux,uy=math.cos(a),math.sin(a);vx,vy=-uy,ux
        p=[(cx+ux*2+vx*.12,cy+uy*2+vy*.12,24),(cx+ux*6+vx*.12,cy+uy*6+vy*.12,16),(cx+ux*2+vx*.12,cy+uy*2+vy*.12,16)]
        q=[(x-vx*.24,y-vy*.24,z)for x,y,z in p];g.mesh(p+q,[(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)],'silver')
    # Static back gantry and triangular braces, visually supporting the monument.
    for x in(-5,5):g.tube((x,-1,12),(x,-1,119),.55,'metal',8)
    for z in range(18,118,10):
        g.tube((-5,-1,z),(5,-1,z+10),.2,'metal',5);g.tube((5,-1,z),(-5,-1,z+10),.2,'metal',5)
    for side in(-1,1):g.tube((side*20,-12,3),(side*5,-1,55),.45,'metal',8)
    return g.build('SoyuzMuseum')


def theatre(Geometry, window):
    g=Geometry()
    # Distinct compressed Opera composition: shallow wings, raised corner bays, portico.
    g.box((0,-4,15),(190,58,30),'ivoryStone')
    g.box((0,-5,23),(58,60,46),'ivoryStone')
    for side in(-1,1):
        g.box((side*84,6,16),(24,58,32),'ivoryStone')
        for floor in range(2):
            for col in range(6):
                x=side*(34+col*6.5)
                window(g,x,25.9,7+floor*10,3.25,5.6)
                g.box((x,26.2,6.5+floor*10),(4.5,.55,.45),'ivoryStone')
        for col in range(7):
            x=side*(30.5+col*6.5)
            g.box((x,26,17),(.55,.55,21),'cream')
            g.box((x,26.1,27.3),(1.05,.75,.6),'ivoryStone')
        # Original abstract relief panels, no copied figurative sculpture.
        g.box((side*84,35.2,18),(13,.4,21),'stone')
        g.box((side*84,35.5,18),(11.8,.3,20),'ivoryStone')
        for x in(side*77,side*91):
            g.box((x,35.8,18),(1.1,1,23),'cream')
            g.box((x,36,29),(1.8,1.5,.8),'cream')
        for z in(13,20,26):
            g.box((side*84,35.8,z),(5,.6,2),'cream')
            g.tube((side*86,36,z-1),(side*82,36,z+1),.35,'stone',5)
        for y in(-17,-6,5,16,27):
            g.box((side*96.1,y,16),(.3,3.5,17),'dark')
            g.box((side*96.4,y,16),(.2,3.1,16.5),'glass')
            for dy in(-2.1,2.1):g.box((side*96.5,y+dy,16),(.55,.45,18),'cream')
        for z in(1,5,30.3,32.5):g.box((side*84,6,z),(26,60,.5),'cream')
    g.box((0,25.2,20),(51,.25,35),'dark')
    for x in(-20,-10,0,10,20):
        window(g,x,25.8,5,7,30)
        for z in(13,22):g.box((x,25.9,z),(7.5,.4,.35),'silver')
    for z,w,d in((1,194,62),(5,192,60),(30.5,192,61)):
        g.box((0,-4,z),(w,d,.55),'ivoryStone')
    for step in range(6):g.box((0,34+step*.65,step*.3+.2),(66,17-step*1.3,.35),'stone')
    for x in(-25,-15,-5,5,15,25):
        g.tube((x,34,2.5),(x,34,39),1.35,'ivoryStone',16,top_radius=1.15)
        g.tube((x,34,2.4),(x,34,3.3),1.75,'cream',16)
        g.box((x,34,39.5),(3.7,3.7,1),'ivoryStone')
        for sign in(-1,1):g.tube((x+sign*1.2,34,39),(x+sign*1.2,34,40),.38,'cream',8)
    for z,w,d,h in((41,68,17,1),(43.5,69,18,4),(46,71,19,.7),(47,71,19,.35)):
        g.box((0,33,z),(w,d,h),'ivoryStone')
    g.box((0,32,49),(68,17,5),'ivoryStone')
    for x in(-25,-8,8,25):
        g.box((x,31,52),(4.2,3.2,2),'cream')
        g.tube((x,31,53),(x,31,55),1.1,'ivoryStone',8,top_radius=.2)
    g.box((0,-4,46.5),(61,61,1),'roof')
    g.box((0,-13,50),(44,28,7),'ivoryStone')
    g.box((0,-13,53.8),(46,30,.6),'roof')
    for x in(-75,-50,-25,0,25,50,75):
        g.box((x,-33.2,18),(6,.3,8),'glass')
        g.box((x,-33.5,18),(.4,.3,8.5),'cream')
        g.box((x+7,-33.6,16),(1,1,26),'ivoryStone')
    g.box((0,-34,7),(16,.35,12),'dark')
    g.box((0,-36,14),(20,7,.5),'roof')
    return g.build('KuibyshevOpera')
