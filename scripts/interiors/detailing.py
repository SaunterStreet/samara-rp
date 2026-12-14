"""Room-scale joinery, equipment and still lifes for the inhabited-city pass.

All geometry is authored in Studio studs. These pieces use native materials and
one-sided drawn panels, and introduce no content IDs or network dependencies.
"""

from math import cos, sin, radians


def ellipsoid(r, name, x, y, z, size, color, yaw=0):
    r.box(name, (x,y,z), size, color, yaw=yaw, shape="Ball")


def vessel(r, name, x, bottom, z, diameter, height, color):
    r.box(name, (x,bottom+height/2,z), (diameter,height,diameter), color, shape="UprightCylinder")


def book(r, x, y, z, w, d, cover, yaw=0):
    r.box('BookPages',(x,y+.10,z),(w-.07,.16,d-.06),'ivory',yaw=yaw)
    for offset in (.014,.196):
        r.box('BoundCover',(x,y+offset,z),(w,.028,d),cover,yaw=yaw)


def picture(r, x, y, z, width, height, subject, yaw=0):
    # An original painting or diagram is a single vector-art surface on a mounted frame.
    # Full panels hang flush against the inside plaster; a poster behind a wall
    # or over a window would disappear from the side approach.
    if yaw in (-90,90):
        x=(r.w/2-.57)*(1 if yaw==-90 else -1)
    r.box('FramedPrint',(x,y,z),(width,height,.16),'walnut',yaw=yaw)
    r.pieces[-1]['panel']=subject


def rug(r,x,z,w,d,pattern):
    r.box('WovenRug',(x,.04,z),(w,.08,d),'wool')
    r.pieces[-1]['weave']=pattern


def parcel(r,x,bottom,z,w,d,h,yaw=0):
    r.box('SealedParcel',(x,bottom+h/2,z),(w,h,d),'cardboard',yaw=yaw)
    r.box('PackingBand',(x,bottom+h+.016,z),(.20,.032,d*.95),'butter',yaw=yaw)


def mug(r,x,top,z,color):
    vessel(r,'Cup',x,top,z,.43,.48,color)
    vessel(r,'Tea',x,top+.48,z,.34,.018,'coffee')
    ellipsoid(r,'CupHandle',x+.235,top+.29,z,(.17,.29,.12),color)


def cushion(r,x,y,z,w,h,d,c,yaw=0):
    ellipsoid(r,'Cushion',x,y,z,(w,h,d),c,yaw)


def radiator(r, x,z):
    for i in range(7):
        r.box('RadiatorFin',(x+(i-3)*.35,1.90,z),(.26,2.42,.45),'enamel')
    for y in (1.12,2.71):
        r.box('RadiatorHeader',(x,y,z+.03),(2.59,.18,.28),'enamel')


def flowers(r,x,y,z):
    vessel(r,'PotteryVase',x,y,z,.68,.74,'ceramic')
    for i in range(5):
        a=radians(i*72+18); dx=.25*cos(a);dz=.25*sin(a);h=.45+(i%3)*.20
        r.box('FlowerStem',(x+dx,y+.74+h/2,z+dz),(.045,h,.045),'moss')
        ellipsoid(r,'FlowerHead',x+dx,y+.74+h,z+dz,(.37,.22,.36),('marigold','brick','butter')[i%3])


def tea_service(r,x,y,z):
    vessel(r,'TeaTray',x,y,z,1.72,.075,'brass')
    ellipsoid(r,'TeaPot',x-.19,y+.41,z,(.85,.67,.76),'enamel')
    vessel(r,'TeaLid',x-.19,y+.73,z,.35,.10,'ceramic')
    mug(r,x+.48,y+.08,z+.20,'ceramic')


def home(r):
    old = r.id=='ApartmentKhrushchev'
    panel = r.id=='ApartmentPanel'
    bedx,bedz=(10,-7.8) if old else (-14.7,-9.7) if panel else (16,-7.2)
    sx,sz=(8,8.4) if old else (-13,8) if panel else (-4.6,6.1)
    kx,kz=(-10.6,-11.2) if old else (13.6,-14) if panel else (-15,-13.4)
    oak = 'lacquer' if old else 'ash' if panel else 'walnut'
    # Three kitchen types, each with working-height counters and upper storage.
    for i in range(3):
        cx=kx-1.62+1.65*i
        r.box('WallCabinet',(cx,6.08,kz-.61),(1.60,2.48,1.18),oak)
        r.box('CupboardDoor',(cx,6.08,kz+.017),(1.52,2.37,.075),'enamel' if i==1 else 'celadon')
        r.box('CupboardHandle',(cx+.46,5.36,kz+.10),(.32,.09,.09),'metal')
    r.box('KitchenBacksplash',(kx,4.05,kz-1.30),(5.1,1.40,.09),'milkglass')
    r.box('RangeHood',(kx+4.55,6.82,kz-.30),(3.38,.56,1.72),'enamel')
    r.box('HoodFlue',(kx+4.55,7.91,kz-.80),(1.32,1.62,.74),'metal')
    vessel(r,'EnamelPot',kx+4.10,3.44,kz-.39,1.10,.62,'ceramic')
    vessel(r,'PotLid',kx+4.10,4.08,kz-.39,1.17,.10,'metal')
    r.box('PotGrip',(kx+4.10,4.22,kz-.39),(.33,.19,.13),'coal')
    r.box('Headboard',(bedx,2.34,bedz-3.80),(4.88,3.37,.24),oak)
    for j in range(3):
        r.box('QuiltSeam',(bedx,2.418,bedz-.53+j*1.19),(4.42,.035,.07),'enamel')
    nx=bedx+3.42
    r.box('BedsideTable',(nx,1.24,bedz-2.55),(1.72,2.48,1.93),oak,True)
    book(r,nx,2.48,bedz-2.55,1.19,.83,'clay',-8)
    picture(r,bedx,6.72,bedz,4.9,2.9,'river' if old else 'meadow' if panel else 'arches',90 if panel else -90)
    rug(r,sx,sz-1.10,8.55,5.61,'steppe' if old else 'copper' if panel else 'reed')
    tea_table=(8,1.94,5.3) if old else (15,3.14,1.3) if panel else (-4.6,1.84,9.4)
    tea_service(r,*tea_table)
    # Real upholstered sofa from the owner's palette replaces the rigid bench assembly.
    key='Divan' if old else 'ReadingSofa' if panel else 'CornerSofa'
    r.pieces[:]=[p for p in r.pieces if not p['key'].startswith(key)]
    for x,z in [(-r.w*.255,-r.d/2+.60),(r.w*.23,-r.d/2+.60)]:
        radiator(r,x,z)
    # A different practical storage arrangement for each apartment and a dressed entrance.
    if old:
        r.box('Wardrobe',(13.85,3.43,4.35),(3.08,6.86,2.10),'lacquer',True)
        for xx in (13.14,14.57):
            r.box('WardrobePanel',(xx,3.50,5.43),(1.33,6.52,.06),'ochre')
            r.box('WardrobePull',(13.77 if xx<14 else 13.97,3.42,5.52),(.08,.70,.12),'brass')
        flowers(r,-11.52,3.14,-2.82)
        picture(r,-r.w/2+.35,6.0,1.0,4.4,2.95,'meadow',90)
    elif panel:
        flowers(r,-8.98,3.14,-12.55)
        book(r,-7.65,3.14,-12.7,1.48,1.16,'blue',7)
        picture(r,-r.w/2+.35,6.05,8.15,6.15,3.10,'river',90)
    else:
        book(r,-18.96,2.80,2.45,1.85,1.10,'ochre',4)
        flowers(r,-12.9,3.59,-6)
        picture(r,-r.w/2+.35,6.50,-3.25,5.96,3.66,'arches',90)
    ax=r.markers['Exit']['position'][0]
    along=1 if ax<0 else -1
    cx=ax+along*4.33
    r.box('HallPegRail',(cx,5.85,r.d/2-.57),(3.72,.42,.35),oak)
    for i in (-1,0,1):
        ellipsoid(r,'Peg',cx+i,5.90,r.d/2-.85,(.18,.27,.38),'brass')
    r.box('WoolScarf',(cx+.95,4.43,r.d/2-.88),(.41,2.54,.16),'brick')
    rug(r,ax,r.d/2-2.95,4.51,2.13,'doormat')


def paper_tray(r,x,y,z):
    r.box('InTray',(x,y+.10,z),(1.68,.20,1.22),'slate')
    for i in range(3):
        r.box('Paper',(x+.02*i,y+.218+.045*i,z),(1.39,.041,.98),'ivory',yaw=-3+i*2)


def public(r):
    room=r.id
    if room=='Station':
        # Waiting hall with travel luggage, racks and a route panel by the ticket hall.
        for x,z,w,h,tint in ((-18,4.4,1.80,2.50,'brick'),(-15.9,4.2,1.57,1.94,'teal'),(.4,9.45,1.68,2.24,'ochre')):
            r.box('Suitcase',(x,h/2+.18,z),(w,h,.89),tint,True)
            r.box('LuggageHandle',(x,h+.49,z),(.68,.15,.18),'coal')
            for side in (-1,1):
                r.box('PullTube',(x+side*.27,h+.32,z),(.09,.37,.1),'metal')
                ellipsoid(r,'Caster',x+side*w*.34,.17,z,(.27,.30,.30),'coal')
        picture(r,-24.4,6.5,-5.4,6.35,3.0,'network',90)
    elif room=='Bank':
        for x in (-12,0,12):
            r.box('DeskPrivacyScreen',(x-3.96,4.77,-6.77),(.13,1.84,1.86),'milkglass')
            vessel(r,'PenCup',x+.32,3.72,-7.12,.45,.55,'metal')
            for j in range(3): r.box('Pen',(x+.23+j*.09,4.34,-7.12),(.06,.55,.06),'navy')
        picture(r,20.13,6.58,5.6,6,3.4,'river',-90)
    elif room=='PhoneShop':
        for i,x in enumerate((-11,-2,8)):
            for j in range(4):
                r.box('AccessoryPackage',(x+(j-1.5)*1.21,5.65,-10.2),(.85,1.15,.16),('ceramic','slate','brick','moss')[(i+j)%4])
            r.box('AccessoryRail',(x,6.28,-10.3),(5,.12,.21),'metal')
        book(r,8.1,3.75,5,1.30,.86,'navy')
    elif room=='Pizzeria':
        for x,z in ((-15,0),(-6,8)):
            vessel(r,'DiningPlate',x-1.20,3.14,z,1.61,.10,'enamel')
            vessel(r,'FreshPizza',x-1.20,3.24,z,1.43,.11,'ochre')
            for dx,dz in ((-.2,.26),(.3,-.13),(-.34,-.19)):
                vessel(r,'Tomato',x-1.20+dx,3.352,z+dz,.29,.05,'brick')
            mug(r,x+1.45,3.14,z,'cream')
        for i,cz in enumerate((-13.4,-12.8)):
            r.box('PeelBlade',(10,4.7+i*1.4,cz),(.85,1.48,.11),'oak')
            r.box('PeelHandle',(10,6.3+i*1.4,cz),(.16,1.83,.12),'walnut')
    elif room=='Dormitory':
        rug(r,14.3,-5.3,4.7,5.0,'reed')
        picture(r,18.9,7.05,-15.62,5.6,3.2,'meadow')
        cushion(r,19,3.00,-12.2,2.6,.59,1.28,'ochre')
        flowers(r,22.0,8,-3.9)
    elif room=='Workshop':
        for x in (-16,-6,4):
            r.box('FeedScrew',(x,3.30,-6.45),(4.50,.19,.21),'metal')
            r.box('DriveBelt',(x-2.1,3.84,-9.08),(1.40,1.63,.38),'navy')
            ellipsoid(r,'Handwheel',x+.71,2.79,-6.11,(.73,.73,.17),'red')
        picture(r,-22.43,6.8,-7.2,6.70,3.1,'workshop',90)
    elif room=='Grocery':
        for j,(x,z) in enumerate(((-12,-7),(2,-7),(-14,4.8))):
            r.box('ProduceCrate',(x,4.73,z+.10),(4.5,1.05,1.55),'lacquer')
            for i in range(7):
                ellipsoid(r,'Produce',x+(i%4-1.5)*.79,5.34+.1*(i%2),z+(i//4-.5)*.63,(.79,.7,.71),('marigold','moss','brick')[j])
    elif room=='Cafe':
        for x,z in ((-9,-7),(-8.8,1.5),(7.8,10.4)): tea_service(r,x,3.14,z)
        picture(r,-15.6,6.63,-3.6,5.70,3.3,'arches',90)
        for i in range(4):
            ellipsoid(r,'Bun',5.78+i*.83,4.11,2.22,(.68,.39,.75),'ochre')
    elif room=='Dealer':
        for i in range(5):
            x=-19+i*6.7
            r.box('SwatchCard',(x,3.13,-12.88),(1.41,.54,.095),'ivory')
        picture(r,-28.6,7.64,-3.8,10,4.65,'workshop',90)
        paper_tray(r,11.9,3.73,5.64)
    elif room=='Mechanic':
        for ix in range(3):
            for iy in range(2):
                x=11.7+ix*2.64
                ellipsoid(r,'Tyre',x,1.32+iy*1.84,-13,(1.75,1.75,1.03),'rubber')
                ellipsoid(r,'WheelHub',x,1.32+iy*1.84,-12.53,(.89,.89,.18),'metal')
        for i in range(4):
            r.box('SocketDrawer',(-19.6+i*1.49,3.46,-8.62),(1.27,.43,1.0),'brick')
        picture(r,-26.43,7.4,-7.1,7.4,3.5,'workshop',90)
    elif room=='PostOffice':
        for i in range(3): parcel(r,-14.45+i*1.38,3.14,6.9,1.18,.84,.62+(.16*i),yaw=4-3*i)
        paper_tray(r,-8.8,3.73,-4.3)
        for x in (-14.2,-10.2,-6.2):
            for y in (2.4,4.0,5.6):r.box('MailSlot',(x,y+.18,-13.155),(1.05,.115,.04),'coal')
    elif room=='Police':
        paper_tray(r,6.15,3.73,-3.52)
        r.box('TelephoneBase',(9.2,3.86,-3.15),(1.30,.25,.91),'navy')
        ellipsoid(r,'Receiver',9.2,4.10,-3.44,(1.52,.24,.33),'coal')
        picture(r,17.63,6.75,-1,6.7,3.3,'network',-90)
    elif room=='Clinic':
        for n,(x,z) in enumerate(((-16.5,1.6),(-10.6,1.6))):
            for j in (-1,1):
                cushion(r,x+j*1.11,1.92,z,2.00,.32,1.85,'celadon')
        paper_tray(r,-6.3,3.73,-8)
        picture(r,-22.13,6.75,1.1,6.0,3.6,'meadow',90)
        ellipsoid(r,'ExamBolster',16.79,3.29,-8.0,(1.53,.64,3.15),'enamel')
    elif room=='DrivingSchool':
        for i,x in enumerate((-15,-5)):
            for j,z in enumerate((-4,4.3)):
                book(r,x-.85,3.14,z,1.91,1.27,'brick' if i==j else 'sage',-3+i*8)
                r.box('LessonPencil',(x+1.10,3.175,z),(.08,.07,1.03),'ochre',yaw=12)
        picture(r,-21.6,6.62,-4.2,6.7,3.7,'junction',90)
    elif room=='DispatchOffice':
        picture(r,20.43,6.78,-8,11,4.05,'network',-90)
        mug(r,5.10,3.14,-9.3,'ceramic')
        paper_tray(r,10.7,3.14,-9.4)
    elif room=='YardOffice':
        picture(r,14.43,6.32,-3.55,6.45,2.15,'network',-90)
        mug(r,7.25,3.14,-3.1,'ceramic')
        for x,c in ((-12.3,'brick'),(-9.94,'slate'),(-7.58,'ochre')):
            ellipsoid(r,'HardHat',x,6.55,-9,(1.17,.56,1.41),c)
            ellipsoid(r,'HatBrim',x,6.4,-8.86,(1.33,.17,1.52),c)
    elif room=='CityHall':
        flowers(r,-4.1,3.73,-6.45);paper_tray(r,-11.5,3.73,-6.5)
        picture(r,-24.05,7.75,1,8.4,4.8,'river',90)
    elif room=='FuelShop':
        for j in range(4):
            vessel(r,'TravelFlask',-11.8+j*1.3,4.29,-.16,.62,1.26,('ceramic','slate','brick','moss')[j])
            vessel(r,'FlaskCap',-11.8+j*1.3,5.55,-.16,.48,.18,'metal')
        paper_tray(r,12.4,3.73,3.56)
    elif room=='FreightOffice':
        for i in range(2):
            parcel(r,-15.7+i*2.3,3.73,-3.36,1.94,1.57,.86+i*.32,4-i*7)
        vessel(r,'TapeRoll',-9.2,3.14,-11.6,.70,.30,'butter')
        picture(r,-23.12,6.55,-5.57,7.2,3.72,'network',90)


def finish(room):
    if room.id.startswith('Apartment'): home(room)
    else: public(room)
