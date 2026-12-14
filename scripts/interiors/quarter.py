"""Studio-local quarter interiors, in studs. Build with python scripts/interiors/native.py."""
from copy import deepcopy
from layout import ROOMS as FIRST_BLOCK, Room

# Style varies with construction date and use. Materials are Roblox built-ins.
# Floor, lower wall, plaster, joinery, daylight, ceiling light, window view and fixture layout.
STYLES = {
    'Station': ('stone', 'walnut', 'ivory', 'brass', 'haze', 'opal', 'roofs', 'hall'),
    'Bank': ('stone', 'sage', 'ivory', 'teal', 'day', 'paper', 'avenue', 'slots'),
    'PhoneShop': ('ash', 'ivory', 'chalk', 'blue', 'day', 'paper', 'avenue', 'slots'),
    'Pizzeria': ('terracotta', 'clay', 'cream', 'oak', 'haze', 'opal', 'yard', 'pendant'),
    'Dormitory': ('lino', 'celadon', 'wheat', 'oak', 'mist', 'opal', 'yard', 'corridor'),
    'Workshop': ('shopfloor', 'slate', 'chalk', 'metal', 'mist', 'paper', 'works', 'bay'),
    'ApartmentKhrushchev': ('parquet', 'wheat', 'linen', 'walnut', 'haze', 'opal', 'yard', 'home'),
    'ApartmentPanel': ('lino', 'sage', 'ivory', 'oak', 'mist', 'opal', 'yard', 'home'),
    'ApartmentModern': ('ash', 'linen', 'chalk', 'walnut', 'day', 'paper', 'avenue', 'slots'),
    'Grocery': ('terrazzo', 'sage', 'wheat', 'teal', 'day', 'paper', 'avenue', 'bay'),
    'Cafe': ('walnut', 'clay', 'wheat', 'brass', 'haze', 'opal', 'roofs', 'pendant'),
    'Dealer': ('stone', 'slate', 'chalk', 'metal', 'day', 'paper', 'avenue', 'slots'),
    'Mechanic': ('shopfloor', 'slate', 'cement', 'metal', 'mist', 'paper', 'works', 'bay'),
    'PostOffice': ('lino', 'blue', 'ivory', 'oak', 'mist', 'opal', 'roofs', 'corridor'),
    'Police': ('stone', 'slate', 'ivory', 'navy', 'mist', 'paper', 'avenue', 'corridor'),
    'Clinic': ('lino', 'celadon', 'chalk', 'ash', 'day', 'paper', 'yard', 'slots'),
    'DrivingSchool': ('parquet', 'sage', 'wheat', 'oak', 'haze', 'opal', 'avenue', 'hall'),
    'DispatchOffice': ('lino', 'slate', 'ivory', 'teal', 'mist', 'paper', 'works', 'corridor'),
    'YardOffice': ('shopfloor', 'sage', 'linen', 'walnut', 'mist', 'opal', 'works', 'bay'),
    'CityHall': ('terrazzo', 'walnut', 'ivory', 'brass', 'haze', 'opal', 'roofs', 'hall'),
    'FuelShop': ('stone', 'blue', 'chalk', 'slate', 'day', 'paper', 'avenue', 'slots'),
    'FreightOffice': ('shopfloor', 'brick', 'wheat', 'metal', 'mist', 'paper', 'works', 'bay'),
}
SWATCHES = {
    'stone': ('aaa39a',800), 'walnut': ('795842',528), 'ivory': ('e8e3d2',272),
    'brass': ('aa9368',1088), 'haze': ('b9c9c9',272), 'opal': ('ffe3af',288),
    'sage': ('95a493',272), 'day': ('c3dce3',272), 'paper': ('fff4db',288),
    'ash': ('b9ab94',528), 'chalk': ('d9dfd9',272), 'terracotta': ('ad795e',800),
    'clay': ('b8876e',816), 'celadon': ('94b8ae',272), 'lino': ('9dada7',272),
    'wheat': ('dbcead',272), 'mist': ('c7ceca',272), 'shopfloor': ('848a86',816),
    'cement': ('c2c0b5',816), 'slate': ('586b73',272), 'parquet': ('a48662',528),
    'linen': ('ddd3bc',272), 'hedge': ('77887d',272), 'distant': ('91a3a4',272),
    'wool': ('986b52',272), 'enamel': ('eee8d5',272), 'ceramic': ('638589',272),
    'coffee': ('4e3628',272), 'milkglass': ('c1cdbf',272), 'lacquer': ('a7825f',512),
    'ochre': ('c2945d',272), 'cardboard': ('b59469',272), 'rubber': ('373b3b',272),
    'marigold': ('d69b50',272), 'silk': ('d1b69c',272), 'canopy': ('708b71',272),
    'farhill': ('9cafac',272), 'riverblue': ('89a8b3',272), 'brick': ('aa8979',848), 'coal': ('4a504e',272), 'copper': ('a46f53',1088),
    'peach': ('e0b28a',272), 'moss': ('77876a',272), 'butter': ('eac489',272),
}
SHELL_KEYS = {'Floor','Ceiling','SideWall','SideRail','BackWall','FrontWall','Wainscot',
              'LightHousing','WarmLight','WindowRecess','Window','Mullion','Sill'}
NEW = {}


def window(room, x, width, view):
    """An actual reveal with a recessed city silhouette, divided lights and sill."""
    _,_,_,trim,sky,_,_,_ = STYLES[room.id]
    z = -room.d/2
    sill = 4.1 if room.id not in ('Workshop','Mechanic') else 6.8
    top = min(room.h-1, sill + (7 if room.id in ('Dealer','Station') else 4.6))
    mid = (sill+top)/2
    height = top-sill
    room.box('WindowLintel',(x,(room.h+top)/2,z),(width,room.h-top,.48),'ivory',True)
    room.box('WindowSpandrel',(x,sill/2,z),(width,sill,.48),STYLES[room.id][2],True)
    # The view is a recessed three-dimensional scene. Opaque returns at either
    # side seal the room even when the player stands close to an edge of the window.
    room.box('Daylight',(x,mid,z-2.48),(width+1,height+.5,.20),sky)
    for side in (-1,1):
        room.box('WindowReveal',(x+side*(width/2-.04),mid,z-1.16),(.09,height,2.32),'ivory')
    room.box('OuterSill',(x,sill+.04,z-1.15),(width,.09,2.31),'stone')
    room.box('OuterSoffit',(x,top-.04,z-1.15),(width,.09,2.31),'ivory')
    room.box('RiverBank',(x,sill+height*.19,z-2.2),(width,.38*height,.12),'farhill',shape='Ball')
    for i, fraction in enumerate((.16,.48,.78)):
        h = height * {'yard':(.27,.51,.32),'roofs':(.42,.57,.36),'works':(.30,.45,.35),
                      'avenue':(.57,.31,.47)}[view][i]
        bx=x-width/2+width*fraction
        room.box('DistantHouse',(bx,sill+h/2,z-1.79),(width*.29,h,.18),
                 ('distant','wheat','brick')[(i+len(room.id))%3])
        room.box('DistantCornice',(bx,sill+h,z-1.79),(width*.30,.13,.22),'slate')
        for j in range(3):
            for k in range(2):
                if (k+.6)*.53<h:
                    room.box('DistantWindow',(bx+(j-1)*width*.073,sill+h-.32-.53*k,z-1.67),
                             (width*.041,.23,.04),'milkglass')
        if view=='works' and i==1:
            room.box('Chimney',(bx-width*.06,sill+h+.47,z-1.79),(.29,.94,.11),'brick')
    if view!='works':
        bx=x+width*(.22 if view=='yard' else -.27)
        room.box('FarTreeTrunk',(bx,sill+height*.17,z-.97),(.16,height*.34,.18),'walnut')
        for dx,dy in ((-.08,.39),(.06,.43),(-.01,.53)):
            room.box('FarTreeCrown',(bx+dx*width,sill+dy*height,z-.87),(.22*width,.29*height,.25),'canopy',shape='Ball')
    room.box('LowHedge',(x,sill+.22,z-.58),(width,.44,.25),'hedge')
    if room.id.startswith('Apartment') or room.id in ('Dormitory','Cafe'):
        for side in (-1,1):
            edge=x+side*(width/2-.31)
            for ix in range(3):
                room.box('CurtainFold',(edge-side*ix*.22,mid+.12,z+.37+ix%2*.09),
                         (.24,height+.07,.16),'silk' if ix!=1 else 'enamel')
        room.box('CurtainRail',(x,top+.19,z+.47),(width+.58,.12,.12),'brass')
    for dx in (-width/2+.09,0,width/2-.09):
        room.box('Casement',(x+dx,mid,z+.04),(.18,height,.28),trim)
    room.box('Transom',(x,top-.81,z+.05),(width-.36,.12,.23),trim)
    room.box('Windowsill',(x,sill-.073,z+.205),(width+.16,.14,.82),trim)
    # Invisible glazing retains a physical wall across the opening.
    room.box('WindowGuard',(x,mid,z),(width,height,.12),sky,True)
    room.pieces[-1]['invisible'] = True


def shell(room, entrances=0):
    w,d,h = room.w,room.d,room.h
    floor,panel,wall,trim,_,lamp,view,style=STYLES[room.id]
    room.box('Floor',(0,-.23,0),(w,.46,d),floor,True)
    room.box('Ceiling',(0,h+.18,0),(w,.36,d),'ivory',True)
    # Walls meet edge-to-edge, including the inlaid split-level finish.
    for x in (-w/2+.24,w/2-.24):
        room.box('Dado',(x,1.25,0),(.48,2.5,d),panel,True)
        room.box('SideWall',(x,(h+2.5)/2,0),(.48,h-2.5,d),wall,True)
        room.box('PictureRail',(x + (.28 if x<0 else -.28),2.53,0),(.08,.12,d-.96),trim)
    room.box('FrontWall',(0,h/2,d/2-.24),(w-.96,h,.48),wall,True)
    widths = [(w*.22,w*-.255),(w*.27,w*.23)] if w<47 else [(w*.18,w*-.32),(w*.18,0),(w*.18,w*.32)]
    left=-w/2+.48
    for width,x in widths:
        stop=x-width/2
        room.box('Pier',((left+stop)/2,h/2,-d/2),(stop-left,h,.48),wall,True)
        window(room,x,width,view)
        left=x+width/2
    right=w/2-.48
    room.box('Pier',((left+right)/2,h/2,-d/2),(right-left,h,.48),wall,True)
    if entrances is not None:
        room.door('StreetDoor',entrances,d/2-.65)
        room.mark('Exit',entrances,d/2-2.9)
        room.mark('SpawnIn',entrances,d/2-5.8,3.25)
    entry_x=room.markers['Exit']['position'][0]
    # The arrival camera looks towards the handle. Keep the entire native prompt
    # inside the viewport on entry; the previous exit was below and behind it.
    room.mark('Exit',entry_x,d/2-1.10,4.1)
    room.markers['SpawnIn']['yaw']=180
    room.sign('ExitPlaque','ВЫХОД',entry_x,8.95,d/2-.69,3.6,.73,'teal')
    room.pieces[-1]['yaw']=180
    room.box('InsideLatch',(entry_x-1.1,3.6,d/2-.92),(.56,.14,.20),'metal')
    if style=='hall':
        sites=[(-.27,-.21),(.26,-.21),(-.27,.21),(.26,.21)]
        for z in (-.34,0,.34):
            room.box('CeilingRib',(0,h-.23,d*z),(w-.96,.46,.68),trim)
    elif style=='bay':
        sites=[(-.27,-.21),(.27,-.21),(-.27,.21),(.27,.21)]
        for x in (-w*.29,w*.29):
            room.box('CableTray',(x,h-.21,0),(.5,.42,d-.96),'metal')
    elif style=='pendant':
        sites=[(-.30,-.02),(-.21,.25),(.20,-.25),(.29,.12)]
    elif style=='home':
        sites=[(-.23,-.23),(.26,-.20),(-.2,.25),(.28,.19)]
    elif style=='corridor':
        sites=[(-.30,-.21),(.20,-.22),(-.23,.24),(.24,.22)]
    else:
        sites=[(-.29,-.19),(.27,-.23),(-.21,.20),(.25,.24)]
    for fx,fz in sites:
        x,z=fx*w,fz*d
        drop = 1.2 if style in ('pendant','home') else .48
        room.box('Suspension',(x,h-drop/2,z),(.12,drop,.12),trim)
        size = (2.25,.40,2.1) if style in ('home','pendant','hall') else (4.8,.18,.9)
        room.box('Lampshade',(x,h-drop-size[1]/2,z),size,trim)
        room.box('RoomLamp',(x,h-drop-size[1]-.06,z),(size[0]*.87,.12,size[2]*.86),lamp)
        room.pieces[-1]['light'] = (32 if w>40 else 23, 1.35 if style=='bay' else .95, lamp)
        if style in ('home','pendant','hall'):
            for piece in room.pieces[-2:]:
                if piece['key']=='Lampshade': piece['shape']='UprightCylinder'
                elif piece['key']=='RoomLamp':
                    piece['shape']='Ball'
                    piece['size'][1] = .64
                    piece['pos'][1] -= .26
        if style=='home' and fx<0 and fz<0:
            for side in (-1,1):
                room.box('ChandelierArm',(x+side*1.26,h-drop+.05,z),(1.57,.14,.15),'brass')
                room.box('OpalGlobe',(x+side*1.91,h-drop-.21,z),(.69,.71,.69),'opal', shape='Ball')



def opening(room,key,x,z,length,gap=5,along_x=True,mat='ivory',offset=0):
    h=room.h
    for start,end in [(-length/2,offset-gap/2),(offset+gap/2,length/2)]:
        if end<=start: continue
        mid=(start+end)/2
        room.box(key,(x+mid if along_x else x,h/2,z if along_x else z+mid),
                 (end-start if along_x else .40,h,.40 if along_x else end-start),mat,True)
    room.box(key+'Header',(x+offset if along_x else x,(h+8.25)/2,z if along_x else z+offset),
             (gap if along_x else .40,h-8.25,.40 if along_x else gap),mat,True)


def unit(room,key,x,z,w,h,d,mat='oak'):
    room.box(key,(x,h/2,z),(w,h,d),mat,True)
    for dx in (-w*.22,w*.22):
        room.box('Pull',(x+dx,h*.67,z+d/2+.08),(.55,.12,.16),'metal')


def bed(room,x,z):
    room.box('Bedstead',(x,.83,z),(4.7,1.66,7.6),'walnut',True)
    room.box('Mattress',(x,1.91,z),(4.57,.50,7.48),'cream')
    room.box('Quilt',(x,2.28,z+.98),(4.60,.24,5.6),STYLES[room.id][1])
    room.box('Pillow',(x,2.407,z-2.55),(3.4,.48,1.6),'ivory')


def kitchen(room,x,z):
    unit(room,'SinkCabinet',x,z,5.2,3.3,2.65)
    room.box('SinkLip',(x,3.39,z),(3.6,.18,2.1),'metal')
    room.box('Basin',(x,3.494,z),(2.80,.028,1.47),'slate')
    room.box('Tap',(x+.8,3.94,z-.68),(.15,.90,.17),'metal')
    unit(room,'Range',x+4.55,z,3.8,3.35,2.65,'ivory')
    for a in (-.76,.76):
        for b in (-.54,.54):
            room.box('Hob',(x+4.55+a,3.39,z+b),(1.08,.08,.84),'coal')
    unit(room,'Cupboard',x-3.9,z,2.5,6.3,2.65,'sage')


def cottage(id, title, w, d, h, entrance):
    r=Room(id,title,w,d,h);shell(r,entrance);NEW[id]=r;return r


def homes():
    r=cottage('ApartmentKhrushchev','Двушка в хрущёвке',33,27,9.8,-8.5)
    opening(r,'KitchenPartition',-3,1.9,21,4.6,False,offset=3)
    opening(r,'BedroomPartition',6.21,0,17.94,4.8,offset=-3.4)
    bed(r,10,-7.8);unit(r,'LinenChest',3,-10.9,4.1,3.7,2.3)
    kitchen(r,-10.6,-11.2);r.table('KitchenTable',-10.9,-2.8,4.2,2.8);r.seat('KitchenChair',-11,0,2.4,'moss')
    r.seat('Divan',8,8.4,7.1,'clay');r.table('TeaTable',8,5.3,3.9,1.9,1.8)
    r=cottage('ApartmentPanel','Трёхкомнатная панелька',42,34,10.5,2.8)
    opening(r,'PassageEast',7,0,29,5.4,False,offset=4.3)
    opening(r,'PassageWest',-5,-1,31,5,False,offset=2)
    opening(r,'ChildrenRoom',-12.7,-2,15.1,4.8,offset=2)
    bed(r,-14.7,-9.7);r.table('Desk',-8.4,-12.9,4.5,2.4)
    kitchen(r,13.6,-14);r.table('DinnerTable',15,1.3,4.6,3);r.seat('KitchenBench',15,-1.7,4,'celadon')
    r.seat('ReadingSofa',-13,8,7.3,'moss');unit(r,'HallCabinet',1,-13,5.2,7,3.1,'walnut')
    r=cottage('ApartmentModern','Квартира с кухней-гостиной',48,32,12,-15)
    opening(r,'QuietWing',5.5,-1.9,27,6,False,mat='linen',offset=3)
    opening(r,'DressingRoom',14.62,6.2,17.4,5.1,mat='linen',offset=1.7)
    bed(r,16,-7.2);unit(r,'Wardrobe',19,12.4,7,7.7,2.5,'ash')
    kitchen(r,-15,-13.4);r.counter('Island',-11,-6,9.8,'walnut',3.35)
    r.seat('CornerSofa',-4.6,6.1,7.3,'sage');r.table('LowTable',-4.6,9.4,3.6,1.8,1.7)
    unit(r,'OpenConsole',-19,2.5,4.1,2.8,1.8,'ash')


def shelf(r,x,z,w,stock=True):
    for dx in (-w/2+.12,w/2-.12):
        r.box('Upright',(x+dx,3,z),(.24,6,2.15),'metal',True)
    for iy,h in enumerate((.6,2.4,4.2)):
        r.box('Shelf',(x,h,z),(w-.48,.18,2.04),'sage',True)
        if stock:
            for j in range(5):
                r.box('Stock',(x+(j-2)*w*.164,h+.66,z),(.12*w,1.13,.94),
                      ('butter','brick','moss','peach','cream')[(iy+j)%5])


def commerce():
    r=cottage('Grocery','Шестёрочка',44,35,12.5,8)
    r.sign('Grocery','Шестёрочка',-9,9.6,-16.8,13.6,2.25,'teal','six')
    shelf(r,-12,-7,10);shelf(r,2,-7,9.8);shelf(r,-14,4.8,8.4)
    for x in (10,15.8):
        unit(r,'Chiller',x,-14.9,5.3,6.6,3,'slate')
        r.box('FridgeGlass',(x,3.8,-13.32),(4.85,4.4,.14),'glass')
    r.counter('CheckOut',13,5.5,8,'sage');r.screen('Register',14.6,4.7,5.5)
    r=cottage('Cafe','Шоколадка',32,30,11,-7)
    opening(r,'KitchenScreen',5.5,-7.2,13,4.55,False,mat='clay')
    r.counter('EspressoBar',8,1.8,10,'walnut');r.sign('Coffee','Шоколадка',-5,8.9,-14.4,11.8,1.8,'clay','shokoladka')
    for x,z in [(-9,-7),(-8.8,1.5),(7.8,10.4)]:
        r.table('CafeTable',x,z,4.15,2.6);r.seat('Booth',x,z-2.15,4.1,'clay')
    unit(r,'EspressoMachine',10,-10.7,4.1,4.7,2.4,'copper')
    r.box('PastryCase',(7.2,4.32,1.8),(4.2,1.18,2.1),'glass')
    r=cottage('Dealer','Автосалон',58,38,15,-14)
    r.sign('Salon','АВТОСАЛОН',0,12,-18.4,16,2.1,'navy');r.counter('Consultant',15,5.6,12,'walnut')
    r.screen('ConsultantDesk',17,4.76,5.5);r.mark('Dealer',14.6,8.8)
    r.seat('Waiting',-23,7,6,'slate')
    for i,(catalog,x) in enumerate((('volna',-12),('yantar',3))):
        r.box('DisplayPodium',(x,.19,-1.4),(11,.38,17.7),'stone',True)
        r.box('CarBodyGuard',(x,2.0,-1.4),(7.3,3.24,13),'slate',True)
        r.pieces[-1]['invisible']=True
        r.mark('Body_'+catalog,x,-1.4,2.91)
        r.mark('Show_'+catalog,x,9.5)
        r.sign('Display'+str(i),('Волна','Янтарь')[i],x,2.26,8.1,3.8,1.25,'navy')
        r.box('InformationStand',(x,1.1,8.06),(.22,2.2,.24),'metal')
    # A design studio display uses swatches, painted quarter-panels and sample wheels.
    for i,tint in enumerate(('blue','moss','clay','cream','teal')):
        x=-19+i*6.7
        r.box('SpecimenStand',(x,1.52,-14.2),(4.5,3.04,2.6),'ash',True)
        r.box('EnamelPanel',(x,3.7,-14.2),(3.8,1.32,1.28),tint)
    r.sign('Samples','ЦВЕТА КУЗОВА',-3,7.4,-14,12,1.6,'navy')
    r=cottage('Mechanic','Мастерская',54,36,15,-15)
    r.counter('ServiceWriter',-17,2.5,10.2,'slate');r.mark('Mechanic',-16,5.7)
    r.table('DiagnosticDesk',-16,-8.5,7.4,3.2);r.screen('Diagnostic',-16,4.45,-8.7);r.mark('Diagnostic',-16,-5.4)
    shelf(r,15,-13,11,False);r.mark('Parts',15,-9.3)
    for x in (1,11):
        r.box('LiftPost',(x,5.35,.5),(.9,10.7,1.1),'blue',True)
        r.box('LiftFoot',(x,.18,.5),(2.4,.36,3.1),'slate',True)
        r.box('LiftArm',(x+(1.3 if x==1 else -1.3),1.15,.5),(3.25,.56,1.05),'butter',True)
    r.mark('Repair',6,5);r.sign('Service','ПРИЁМКА',-17,8,-1.3,8,1.6,'navy')


def civic():
    r=cottage('PostOffice','Городская почта',38,30,11.8,-8)
    r.counter('PostalWindow',-10,-4.3,11,'blue');r.mark('Postal',-10,-.8)
    r.counter('Dispatch',8,-4.3,8.6,'oak');r.mark('Registry',8,-.8)
    shelf(r,11,-11.8,9);r.table('SortingTable',-13,6.8,6,2.8);r.mark('Sorting',-8.2,7)
    r.sign('Office','ГОРОДСКАЯ ПОЧТА',0,9,-14.3,15.2,1.8,'blue')
    for i in range(6):
        x=-14.2+i*2.0
        for y in (2.4,4.0,5.6): r.box('MailLocker',(x,y,-13.9),(1.86,1.48,1.45),'slate')
    r=cottage('Police','Дежурная часть',36,34,11.8,7)
    opening(r,'DutyPartition',1,-6.25,20.6,4.6,False,mat='slate',offset=1)
    r.counter('DutyDesk',9.8,-3.5,11.2,'slate');r.screen('Terminal',12.4,4.7,-3.5)
    r.sign('Duty','ДЕЖУРНАЯ ЧАСТЬ',9.2,8.3,-10.5,12,1.6,'navy')
    r.seat('WaitingBench',-9,8,7,'slate');r.table('FormsTable',-8,-3.5,6,3)
    unit(r,'RecordCabinet',-10.8,-11.9,6.8,6.4,2.5,'sage')
    r=cottage('Clinic','Районная поликлиника',45,34,12.2,-8)
    opening(r,'ExaminationWing',5,-1.5,28,5.3,False,mat='celadon',offset=2)
    r.counter('RegistryWindow',-9,-8,11.6,'celadon');r.screen('Reception',-11,4.7,-8)
    r.sign('Reception','РЕГИСТРАТУРА',-8.6,8.4,-12.4,13.5,1.7,'teal')
    for x in (-16.5,-10.6):r.seat('Waiting',x,1.6,4.8,'sage')
    r.table('ExamCouch',14,-8,8.3,3.5,2.6)
    r.box('Upholstery',(14,2.93,-8),(8.17,.36,3.4),'celadon')
    unit(r,'MedicalCabinet',16,9.6,5,6.4,2.6,'ivory')
    r=cottage('DrivingSchool','Автошкола',44,33,12,13)
    opening(r,'ClassDivision',5.8,-.4,30,5.1,False,mat='wheat',offset=4.2)
    r.counter('Instructor',14,-6.8,10.6,'oak');r.mark('School',14,-3.25)
    r.sign('Course','АВТОШКОЛА',13.8,8.3,-12.3,11.3,1.65,'navy')
    r.sign('Lesson','ДИСТАНЦИЯ  •  ТОРМОЗНОЙ ПУТЬ',-7.5,7.7,-15.8,15.7,2.35,'teal')
    for x in (-15,-5):
        for z in (-4,4.3):
            r.table('TrainingDesk',x,z,5.7,2.7);r.seat('PupilSeat',x,z+2.3,3,'sage')


def dispatch_office():
    r = cottage('DispatchOffice', 'Диспетчерская', 42, 31, 11, -11)
    r.counter('DispatchWindow', 9, -1.4, 14, 'slate')
    r.box('BoothEnd', (16.7, 4.05, -5), (.36, 8.1, 7.6), 'teal', True)
    for x in (2.2, 10.7, 15.8):
        r.box('GlazingPost', (x, 5.7, -1.6), (.17, 3.72, .25), 'metal')
    r.box('BoothGlass', (13.25, 5.7, -1.6), (4.9, 3.70, .12), 'glass')
    r.box('BoothHeader', (9, 7.7, -1.6), (14.3, .35, .4), 'teal')
    r.sign('Dispatch', 'ДИСПЕТЧЕРСКАЯ', 9, 8.46, -1.6, 13.8, 1.12, 'teal')
    r.table('OperatorDesk', 8, -9.4, 8, 3)
    r.screen('ScheduleMonitor', 9.2, 4.45, -9.4, 2.5, 1.45)
    r.seat('RestBench', -12, -4.3, 7.8, 'slate')
    r.sign('Handover', 'ПЕРЕДАЧА СМЕНЫ\nПУТЕВЫЕ ЛИСТЫ   •   ЖУРНАЛ ЛИНИИ', -10, 8.4, -14.9, 15.2, 2.25, 'navy')
    r.table('FormsShelf', -12, -11.1, 7.4, 2.1)
    for i in range(3):
        r.box('Forms', (-14.4+i*2.2, 3.22, -11.1), (1.55, .16, 1.36), 'ivory', yaw=4-i*4)
    r.mark('WindowApproach', 8, 2.9)
    r.mark('RestArea', -12, -.9)


def yard_office():
    r = cottage('YardOffice', 'Бытовка мастера', 30, 25, 10, 7)
    opening(r, 'ChangingRoomWall', -3.5, -1, 20, 5.1, False, 'sage', 3)
    for i in range(3):
        x=-12.3+i*2.36
        unit(r, 'CrewLocker', x, -9, 2.28, 6.35, 2.6, 'slate')
        for y in (5.25, 5.46, 5.67):
            r.box('LockerVent', (x, y, -7.65), (1.16, .075, .045), 'coal')
    r.seat('ChangingBench', -9.4, -3.5, 6.1, 'walnut')
    r.table('ForemanTable', 7.2, -3.1, 8, 3.65)
    r.box('Logbook', (5, 3.23, -3), (1.82, .18, 1.37), 'navy', yaw=-8)
    r.sign('Duty', 'ЖУРНАЛ РАБОТ\nПЛАН УЧАСТКА', 5, 7.95, -11.8, 9.6, 2.22, 'teal')
    r.box('BootMat', (7, .035, 9.3), (6.4, .07, 3.4), 'coal')
    r.mark('ForemanApproach', 7, .4)
    r.mark('ChangingArea', -9, .6)


def city_hall():
    r = cottage('CityHall', 'Городская приёмная', 49, 37, 15, 9.5)
    r.counter('ReceptionCounter', -7.8, -6.4, 18.8, 'walnut')
    r.sign('Reception', 'ГОРОДСКАЯ ПРИЁМНАЯ', -7.3, 10.6, -17.84, 19, 2.08, 'navy')
    r.table('ClerkDesk', -6.7, -12.4, 8.2, 3.2)
    r.screen('ClerkTerminal', -5.7, 4.45, -12.4)
    for x in (-19.8, 4):
        r.box('Pilaster', (x, 4.75, -15), (1, 9.5, 1), 'stone', True)
        r.box('Plinth', (x, .42, -15), (1.4, .84, 1.4), 'walnut', True)
        r.box('Capital', (x, 9.68, -15), (1.5, .36, 1.5), 'brass')
    for z in (-5, 2.6):
        r.seat('PublicBench', 14, z, 9, 'sage')
    r.table('PetitionsDesk', -15.3, 6.4, 7.7, 3)
    r.box('WritingBlotter', (-15, 3.19, 6.4), (4.7, .10, 1.95), 'sage')
    r.box('FormsTray', (-17.7, 3.38, 6.5), (1.3, .44, 1.72), 'walnut')
    r.sign('PublicHours', 'ОБРАЩЕНИЯ ЖИТЕЛЕЙ', 14, 8.8, -17.84, 12.8, 1.54, 'teal')
    r.mark('ReceptionApproach', -8, -2.4)
    r.mark('WritingArea', -15.3, 9.6)


def fuel_shop():
    r = cottage('FuelShop', 'Магазин при АЗС', 35, 29, 10.9, -7.4)
    r.counter('TillCounter', 9, 3.6, 10, 'slate')
    shelf(r, -9.8, -.5, 7.3)
    for x in (-10, -4.5):
        r.box('CoolerInterior', (x, 3.3, -13.30), (5.1, 6.6, .16), 'ivory', True)
        for dx in (-2.43,2.43):
            r.box('CoolerSide', (x+dx, 3.3, -12), (.24, 6.6, 2.75), 'navy', True)
        r.box('CoolerPlinth', (x, .65, -12), (4.86, 1.3, 2.75), 'navy', True)
        r.box('CoolerTop', (x, 6.31, -12), (4.86, .58, 2.75), 'navy', True)
        r.box('CabinetPane', (x, 3.66, -10.67), (4.84, 4.72, .11), 'glass', True)
        for level in (2.22, 4.02):
            r.box('CoolerShelf', (x, level-.57, -12), (4.85, .14, 2.25), 'metal')
            for j, tint in enumerate(('butter','day','moss')):
                r.box('JuiceCarton', (x-1.43+j*1.27, level, -11.65), (.62, 1, .46), tint)
    r.sign('Provisions', 'В ДОРОГУ', -6.7, 8.1, -13.85, 10.1, 1.43, 'navy')
    r.sign('Till', 'КАССА', 9, 8.5, -13.85, 6.3, 1.35, 'teal')
    unit(r, 'CoffeeStand', 10, -10.3, 6.8, 3.2, 2.4, 'walnut')
    r.box('CoffeeMachine', (9.1, 4.42, -10.5), (2.2, 2.44, 1.55), 'metal')
    r.box('Spout', (9.1, 4.44, -9.52), (.38, .45, .4), 'coal')
    r.box('CupStack', (11.3, 3.64, -10.2), (.75, .88, .77), 'ivory')
    r.mark('TillApproach', 9, 7)
    r.mark('ShopAisle', -8, -6)


def freight_office():
    r = cottage('FreightOffice', 'Грузовая экспедиция', 47, 34, 12.8, -14)
    r.counter('ConsignmentWindow', -11.5, -3.4, 12.3, 'walnut')
    r.sign('DispatchSign', 'ЭКСПЕДИЦИЯ\nПРИЁМ НАКЛАДНЫХ', -10.8, 8.7, -15.9, 15.2, 2.55, 'navy')
    r.table('WaybillDesk', -12, -11.5, 8.8, 3)
    r.box('ScalesBase', (-8, 4.15, -3.5), (3.1, .62, 2), 'metal')
    r.box('ScalesPlate', (-8, 4.56, -3.5), (2.78, .20, 1.85), 'slate')
    opening(r, 'WarehouseDivision', .8, -3.7, 24.6, 6, False, 'brick', 3.3)
    for x,z in ((10,-11.4),(15.8,3)):
        shelf(r, x, z, 8, False)
        for i,(dx, y, w, h) in enumerate(((-2.4,1.40,1.75,1.42),(.23,1.51,2.4,1.64),(2.74,3.115,1.55,1.25))):
            pz=z+.09*i
            r.box('ShippingCarton', (x+dx,y,pz), (w,h,1.45), 'peach' if i==1 else 'wheat')
            r.box('PackingTape', (x+dx,y+h/2+.025,pz), (.21,.05,1.45), 'walnut')
    r.box('Pallet', (8.7,.26,6.2), (5.4,.52,4.3), 'walnut', True)
    r.box('Crate', (8.55,1.75,6.35), (4.7,2.46,3.62), 'oak', True)
    r.mark('ReceivingApproach', -12, .2)
    r.mark('SortingAisle', 9.5, -2)


def rooms():
    result=deepcopy(FIRST_BLOCK)
    for room in result.values():
        room.pieces=[part for part in room.pieces if part['key'] not in SHELL_KEYS]
        if room.id=='Dormitory':
            fridge=next(p for p in room.pieces if p['key']=='Fridge')
            fridge['pos'][2]=9.8
            for part in room.pieces:
                if part['key']=='CorridorWall':
                    # Terminate the partition against the inside finish.
                    x,_,_=part['pos'];w=part['size'][0]
                    left=max(-room.w/2+.48,x-w/2);right=min(room.w/2-.48,x+w/2)
                    part['pos'][0]=(left+right)/2;part['size'][0]=right-left
        shell(room,None)
        if room.id=='Dormitory':room.mark('BedSeatAnchor',19,-8.2,2.65)
    homes();commerce();civic()
    dispatch_office();yard_office();city_hall();fuel_shop();freight_office()
    result.update(NEW)
    return result

# Positions reference measured owner Palette.Interior models. Bottom-center placement
# preserves each asset's pivot. Fallback shapes reserve the same place and collision.
FURNITURE = {
    'Station': [('wall_clock',-18,9.4,-16.23,0),('potted_plant_01',22.6,0,12,0)],
    'Bank': [('modern_arm_chair_01',15.5,0,1,175),('potted_plant_02',17.7,0,11.7,0)],
    'PhoneShop': [('CashRegister_01',8.4,3.84,5.15,0),('potted_plant_01',-13.1,0,9,0)],
    'Pizzeria': [('CashRegister_01',6.8,3.84,-6,6),('potted_plant_02',-17.3,0,13.7,0)],
    'Dormitory': [('wall_clock',2.2,7.4,15.17,180),('plastic_monobloc_chair_01',-6.6,0,9.7,25)],
    'Workshop': [('steel_frame_shelves_01',-19.8,0,12.8,90)],
    'ApartmentKhrushchev': [('sofa_02',8,0,8.4,0),('wall_clock',-12.8,6.9,-12.85,0),('desk_lamp_arm_01',3.3,3.7,-10.9,12)],
    'ApartmentPanel': [('sofa_02',-13,0,8,0),('desk_lamp_arm_01',-8.1,3.14,-13,30),('potted_plant_01',-17.7,0,13.4,0)],
    'ApartmentModern': [('sofa_02',-4.6,0,6.1,0),('modern_arm_chair_01',-13.2,0,4.2,-28),('potted_plant_01',1.6,0,-11.8,0)],
    'Grocery': [('CashRegister_01',11.3,3.84,5.5,0),('steel_frame_shelves_01',-18,0,-14.8,0)],
    'Cafe': [('round_wooden_table_01',.7,0,8.6,0),('modern_arm_chair_01',.7,0,12.2,180)],
    'Dealer': [('potted_plant_01',24,0,14.3,0),('modern_arm_chair_01',20,0,10,163)],
    'Mechanic': [('steel_frame_shelves_01',-23,0,-14,0),('metal_office_desk',19,0,11.8,-6)],
    'PostOffice': [('modern_wooden_cabinet',12.5,0,10,0),('wall_clock',1.7,7.7,-14.4,0)],
    'Police': [('metal_office_desk',-10.5,0,-7.8,0),('SchoolChair_01',-11,0,-4.5,-12)],
    'Clinic': [('potted_plant_02',-17,0,12.3,0),('metal_office_desk',14.1,0,3,0)],
    'DrivingSchool': [('standing_chalkboard_01',-.5,0,-12.6,-12),('SchoolChair_01',16.7,0,-10.1,14)],
    'DispatchOffice': [('wall_clock',.6,8.2,-14.82,0),('SchoolChair_01',8.3,0,-12.2,170)],
    'YardOffice': [('SchoolChair_01',7.6,0,-6.1,174),('desk_lamp_arm_01',10,3.14,-3.35,10)],
    'CityHall': [('potted_plant_01',20.6,0,11.5,0),('modern_arm_chair_01',-13.4,0,-12,156)],
    'FuelShop': [('CashRegister_01',8.6,3.84,3.5,5),('steel_frame_shelves_01',-14.3,0,8.2,84)],
    'FreightOffice': [('steel_frame_shelves_01',19.8,0,-12,82),('desk_lamp_arm_01',-15.1,3.14,-11.7,16)],
}

MEASURES = {
    'sofa_02':(6.5,2.5,2.9), 'wall_clock':(1.1,1.2,.1),'potted_plant_01':(2.1,4.8,2.3),'potted_plant_02':(2.5,3,2.3),
    'modern_arm_chair_01':(2.9,3.7,3.5),'plastic_monobloc_chair_01':(2.3,3.1,2.2),
    'SchoolChair_01':(2,3.6,2.4),'steel_frame_shelves_01':(3.9,7.6,1.8),
    'desk_lamp_arm_01':(2.1,2.9,1.3),'CashRegister_01':(2.1,2.3,2.2),
    'round_wooden_table_01':(5,3.6,5),'metal_office_desk':(7.1,2.8,3.4),
    'modern_wooden_cabinet':(8.7,2.4,1.9),'standing_chalkboard_01':(3.3,5.4,2.7),
}

def furnish(room):
    for i,(asset,x,y,z,yaw) in enumerate(FURNITURE[room.id]):
        w,h,d=MEASURES[asset]
        room.box('PaletteSocket',(x,y+h/2,z),(w,h,d),'ivory',y<.15,yaw)
        room.pieces[-1].update(invisible=True, socket=asset)
        start=len(room.pieces)
        if 'plant' in asset:
            room.box('Planter',(x,y+h*.15,z),(w*.72,h*.3,d*.72),'clay')
            room.box('Stems',(x,y+h*.50,z),(.18,h*.46,.18),'walnut')
            for dx,dz,dy in ((-.19,.03,.65),(.18,-.04,.81),(.02,.15,.91)):
                room.box('LeafCluster',(x+dx*w,y+dy*h,z+dz*d),(w*.49,h*.19,d*.47),'moss',yaw=yaw+32)
        elif asset=='sofa_02':
            room.box('SofaBase',(x,y+.86,z),(w-.26,1.34,d-.2),'walnut',yaw=yaw)
            for j in (-1,1):
                room.box('UpholsteredSeat',(x+j*w*.215,y+1.47,z+.17),(w*.45,.52,d*.71),'sage',yaw=yaw,shape='Ball')
                room.box('PaddedArm',(x+j*w*.463,y+1.57,z),(.60,1.18,d),'sage',yaw=yaw,shape='Ball')
            room.box('UpholsteredBack',(x,y+1.83,z-d*.35),(w-.53,1.37,.82),'sage',yaw=yaw,shape='Ball')
        elif 'chair' in asset.lower():
            room.box('Cushion',(x,y+h*.48,z),(w,.40,d*.8),'sage',yaw=yaw)
            room.box('Legs',(x,y+h*.20,z),(w*.7,h*.4,d*.6),'walnut',yaw=yaw)
            room.box('Back',(x,y+h*.76,z-d*.32),(w,h*.48,.28),'sage',yaw=yaw)
        elif 'desk' in asset and 'lamp' not in asset or 'table' in asset:
            room.table('Table',x,z,w,d,h-.14)
        elif 'shelves' in asset:
            for dx in (-w*.45,w*.45):
                room.box('Posts',(x+dx,y+h/2,z),(.2,h,d*.78),'metal')
            for height in (.09,.36,.64,.89):
                room.box('Tray',(x,y+h*height,z),(w,.16,d),'slate')
        elif asset=='desk_lamp_arm_01':
            room.box('Base',(x,y+.12,z),(1.1,.24,.76),'metal')
            room.box('Arm',(x,y+h*.45,z),(.15,h*.86,.19),'slate')
            room.box('Shade',(x+.18,y+h*.91,z),(1,.36,.65),'brass')
        elif asset=='CashRegister_01':
            room.box('Drawer',(x,y+h*.21,z),(w,h*.42,d),'slate')
            room.screen('POS',x,y+h*.72,z,w*.80,h*.44)
        elif asset=='wall_clock':
            room.box('ClockCase',(x,y+h/2,z),(w,h,d),'ivory')
            room.box('ClockHands',(x+.08,y+h*.55,z+d*.62),(.33,.06,.025),'coal')
        elif 'cabinet' in asset:
            unit(room,'Credenza',x,z,w,h,d,'oak')
        else:
            room.box('Board',(x,y+h*.55,z),(w,h*.85,.25),'sage',yaw=yaw)
            room.box('BoardFoot',(x,y+.15,z),(w*.77,.3,d),'walnut',yaw=yaw)
        for piece in room.pieces[start:]:
            piece['fallback']=i
            piece['solid']=False


def district_rooms():
    result=rooms()
    from detailing import finish
    for room in result.values():
        finish(room)
        furnish(room)
    return result
