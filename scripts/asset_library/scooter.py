"""Original delivery scooter shell and wheels, matched to the existing Moped physics mounts.

Blender wheel centres (0,+/-2,-.95), grips (+/-1.05,1.1,2.1), seat top 1.02.
Visual geometry only; never used as a collider or a source of vehicle mass.
"""
import math


def loft(g, profile, material, segments=16):
    """Elliptical sections along Y: y, centre height, half width, half height."""
    v=[(math.cos(i*math.tau/segments)*w,y,z+math.sin(i*math.tau/segments)*h)
       for y,z,w,h in profile for i in range(segments)]
    f=[tuple(reversed(range(segments)))]
    for row in range(len(profile)-1):
        for i in range(segments):
            j=(i+1)%segments
            f.append((row*segments+i,row*segments+j,(row+1)*segments+j,(row+1)*segments+i))
    f.append(tuple(range((len(profile)-1)*segments,len(profile)*segments)))
    g.mesh(v,f,material,True)


def fender(g, y, z, material):
    n=18;v=[]
    for x in(-.31,.31):
        for r in(.97,1.045):
            for i in range(n+1):
                a=.12+(math.pi-.24)*i/n
                v.append((x,y+math.cos(a)*r,z+math.sin(a)*r))
    stride=n+1;faces=[]
    for i in range(n):
        faces.extend([(i,i+1,stride+i+1,stride+i),
                      (2*stride+i,3*stride+i,3*stride+i+1,2*stride+i+1),
                      (stride+i,stride+i+1,3*stride+i+1,3*stride+i),
                      (i,2*stride+i,2*stride+i+1,i+1)])
    faces.extend([(0,stride,3*stride,2*stride),(n,2*stride+n,3*stride+n,stride+n)])
    g.mesh(v,faces,material,True)


def scooter(Geometry):
    g=Geometry()
    # Continuous sculpted rear fairing encloses the battery beneath a long saddle.
    loft(g,[(-2.65,.18,.18,.12),(-2.35,.23,.57,.29),(-1.7,.27,.7,.38),
            (-.6,.25,.67,.36),(.1,.18,.5,.23),(.5,.1,.25,.14)],'teal',20)
    loft(g,[(-1.75,.83,.3,.09),(-1.5,.85,.58,.16),(-.3,.85,.63,.17),(.48,.79,.45,.14),(.64,.75,.18,.08)],'rubber',20)
    # Low step-through floorboard; the rider's feet remain clear of bodywork.
    loft(g,[(-.6,-.06,.5,.09),(.3,-.06,.68,.1),(1.22,-.02,.65,.11),(1.5,.06,.43,.1)],'dark',16)
    for side in(-1,1):
        for y in(-.15,.1,.35,.6,.85,1.1):g.box((side*.49,y,.06),(.18,.07,.025),'rubber')
        g.tube((side*.51,-1.8,-.35),(side*.51,.8,-.19),.09,'metal',8)
        # Rear swing arm and twin shocks align with the existing rear hub.
        g.tube((side*.3,-2,-.95),(side*.44,-.8,-.2),.13,'metal',8)
        g.tube((side*.43,-2,-.72),(side*.55,-1.35,.63),.07,'silver',8)
        for i in range(12):
            y=-1.94+i*.045;z=-.6+i*.094
            g.tube((side*.43-.1,y,z),(side*.43+.1,y+.02,z),.035,'yellow',5)
    for side in(-1,1):g.box((side*.84,1.05,.035),(.4,.6,.13),'rubber')
    # Narrow sculpted leg shield leaves R15 knee targets (+/- .9,1.7,1.1) clear.
    loft(g,[(1.37,.5,.32,.52),(1.68,.84,.5,.79),(1.95,.95,.57,.86),
            (2.11,1.06,.51,.77),(2.22,1.15,.2,.48)],'teal',20)
    # Front fairing vents and flush lamp; separate low mudguard follows the tyre arc.
    for side in(-1,1):
        for i in range(3):g.box((side*.31,2.18,.6+i*.13),(.2,.025,.04),'dark')
    fender(g,2,-.95,'teal');fender(g,-2,-.95,'dark')
    for side in(-1,1):
        g.tube((side*.29,2,-.95),(side*.29,1.46,1.6),.1,'silver',10)
        g.tube((side*.29,2,-.95),(side*.29,1.82,-.1),.14,'metal',10)
    g.tube((0,1.45,1.1),(0,1.1,2.0),.12,'metal',10)
    # Actual handlebar, grips, brake levers and round mirrors at human scale.
    g.tube((-.86,1.1,2.1),(.86,1.1,2.1),.075,'silver',10)
    for side in(-1,1):
        g.tube((side*.85,1.1,2.1),(side*1.25,1.1,2.1),.12,'rubber',12)
        g.tube((side*.82,1.15,2.1),(side*1.23,1.27,2.05),.035,'silver',6)
        g.tube((side*.7,1.15,2.18),(side*.9,1.2,2.73),.035,'silver',7)
        g.tube((side*.93,1.18,2.73),(side*.93,1.27,2.73),.25,'dark',18)
        g.tube((side*.93,1.17,2.73),(side*.93,1.16,2.73),.21,'silver',18)
        g.box((side*.55,2.09,1.7),(.12,.1,.17),'yellow')
    loft(g,[(1,1.98,.15,.16),(1.22,2.03,.48,.24),(1.5,2.02,.46,.24),(1.64,2.0,.22,.13)],'teal',18)
    g.box((0,1.65,2.03),(.57,.08,.24),'lamp')
    g.box((0,1.06,2.19),(.4,.3,.035),'dark')
    # Rear LED, plate bracket, tubular rack and weatherproof rounded delivery box.
    g.box((0,-2.55,.7),(.72,.08,.19),'red')
    g.box((0,-2.51,.13),(.62,.06,.35),'cream')
    for side in(-1,1):
        g.tube((side*.45,-1.7,.8),(side*.53,-2.25,1.25),.065,'metal',8)
        g.tube((side*.53,-2.25,1.25),(side*.53,-3,1.25),.065,'metal',8)
    for y in(-2.15,-2.5,-2.9):g.tube((-.57,y,1.26),(.57,y,1.26),.06,'silver',8)
    # Box cross-section is rounded but has a flat base and visible split lid.
    loft(g,[(-3.28,1.94,.48,.51),(-3.17,1.94,.75,.61),(-1.98,1.94,.75,.61),(-1.87,1.94,.48,.51)],'terracotta',12)
    for side in(-1,1):
        g.box((side*.75,-2.58,1.95),(.035,.96,.35),'cream')
        g.box((side*.76,-2.58,2.23),(.018,1.07,.025),'dark')
    g.box((0,-3.29,1.95),(.36,.04,.17),'dark')
    for x in(-.4,.4):g.box((x,-3.26,1.55),(.22,.035,.08),'red')
    return g.build('DeliveryMopedBody')


def scooter_wheel(Geometry):
    g=Geometry();segments=28
    # Rounded tyre shoulders and a narrower aluminium hub, exact existing radius/width.
    profile=[(-.225,.56),(-.21,.74),(-.15,.835),(-.07,.85),(.07,.85),(.15,.835),(.21,.74),(.225,.56)]
    v=[(x,math.cos(i*math.tau/segments)*r,math.sin(i*math.tau/segments)*r)for x,r in profile for i in range(segments)]
    f=[]
    for row in range(len(profile)-1):
        for i in range(segments):
            j=(i+1)%segments;f.append((row*segments+i,row*segments+j,(row+1)*segments+j,(row+1)*segments+i))
    g.mesh(v,f,'rubber',True)
    for side in(-1,1):
        g.tube((side*.19,0,0),(side*.225,0,0),.57,'silver',28)
        g.tube((side*.227,0,0),(side*.24,0,0),.43,'dark',24)
        g.tube((side*.242,0,0),(side*.25,0,0),.16,'silver',16)
        for i in range(6):
            a=i*math.tau/6
            g.tube((side*.245,.17*math.cos(a),.17*math.sin(a)),(side*.245,.52*math.cos(a+.14),.52*math.sin(a+.14)),.065,'silver',5)
    g.tube((-.29,0,0),(.29,0,0),.12,'metal',12)
    return g.build('MopedWheel')
