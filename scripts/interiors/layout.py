"""Original first-block rooms. All dimensions, anchors and fixtures are Studio-local studs."""
from dataclasses import dataclass,field

ROOMS={}
@dataclass
class Room:
    id:str
    title:str
    w:float
    d:float
    h:float
    pieces:list=field(default_factory=list)
    markers:dict=field(default_factory=dict)
    eye:tuple=()
    def box(self,key,xyz,size,mat,solid=False,yaw=0,shape='Block'):
        self.pieces.append(dict(key=key,pos=list(xyz),size=list(size),mat=mat,solid=solid,yaw=yaw,shape=shape))
    def mark(self,id,x,z,y=2.4,yaw=0):
        self.markers[id]={'position':[x,y,z],'yaw':yaw}
    def sign(self,id,text,x,y,z,w,h,bg='navy',art=None):
        self.box(id,(x,y,z),(w,h,.10),('sign',id,text,bg,art))
    def counter(self,key,x,z,w,mat='oak',h=3.6):
        self.box(key,(x,h/2,z),(w,h,2.7),mat,True)
        self.box(key+'Top',(x,h+.12,z),(w+.3,.24,3),'cream')
        self.box(key+'Skirt',(x,.27,z+1.37),(w-.15,.23,.1),'navy')
    def seat(self,key,x,z,w=2.6,mat='teal'):
        self.box(key+'Seat',(x,1.65,z),(w,.42,2.1),mat,True)
        self.box(key+'Back',(x,2.55,z-1),(w,1.55,.32),mat,True)
        for dx in (-w*.38,w*.38):
            self.box(key+'Leg',(x+dx,.75,z),(.16,1.48,1.5),'metal')
    def table(self,key,x,z,w=4,d=3,h=3):
        self.box(key,(x,h,z),(w,.28,d),'oak',True)
        for dx in (-w*.38,w*.38):
            for dz in (-d*.32,d*.32): self.box(key+'Leg',(x+dx,h/2,z+dz),(.18,h,.18),'metal')
    def screen(self,key,x,y,z,w=1.55,h=1.05):
        self.box(key+'Stand',(x,y-.55*h,z),(.22,.8,.48),'metal')
        self.box(key+'LCD',(x,y,z),(w,h,.18),'navy')
        self.box(key+'Glass',(x,y,z+.105),(w*.88,h*.78,.02),'blue')
    def door(self,key,x,z,w=3.9,h=8.4,open=False):
        for dx in (-w/2,w/2):self.box(key+'Jamb',(x+dx,h/2,z),(.23,h,.46),'oak')
        self.box(key+'Head',(x,h,z),(w+.24,.28,.46),'oak')
        if not open:
            self.box(key+'Leaf',(x,h/2,z),(w-.16,h-.18,.27),'teal',True)
            self.box(key+'Light',(x,h*.68,z+.15),(w*.52,1.65,.05),'glass')
            self.box(key+'Handle',(x+w*.31,3.6,z+.26),(.48,.12,.21),'metal')
    def shell(self):
        w,d,h=self.w,self.d,self.h
        self.box('Floor',(0,-.22,0),(w,.44,d),'terrazzo',True)
        self.box('Ceiling',(0,h+.16,0),(w,.32,d),'cream',True)
        for x in (-w/2,w/2):
            self.box('SideWall',(x,h/2,0),(.5,h,d),'plaster',True)
            self.box('SideRail',(x+(.28 if x<0 else -.28),3,0),(.10,.42,d),'teal')
        for z in (-d/2,d/2):
            self.box('BackWall' if z<0 else 'FrontWall',(0,h/2,z),(w,h,.5),'plaster',True)
            self.box('Wainscot',(0,1.48,z+(.29 if z<0 else -.29)),(w-.5,2.96,.13),'tile')
        self.door('StreetDoor',0,d/2-.45)
        self.mark('Exit',0,d/2-2.8);self.mark('SpawnIn',0,d/2-5.8,3.25)
        for x in (-w*.25,w*.25):
            for z in (-d*.24,d*.24):
                self.box('LightHousing',(x,h-.24,z),(5,.3,1.3),'metal')
                self.box('WarmLight',(x,h-.415,z),(4.7,.08,1.05),'light')
        for x in (-w*.30,w*.30):
            self.box('WindowRecess',(x,8,-d/2+.32),(6.8,4.4,.20),'navy')
            self.box('Window',(x,8,-d/2+.45),(6.4,4,.08),'glass')
            self.box('Mullion',(x,8,-d/2+.51),(.14,4.1,.1),'cream')
            self.box('Sill',(x,5.9,-d/2+.57),(7,.22,.82),'cream')
        ROOMS[self.id]=self

def station():
    r=Room('Station','Самара · вокзал',50,36,15);r.shell()
    for x in (-15,-7,1):r.seat('Waiting',x,1,6.4,'blue');r.seat('Waiting',x,7,6.4,'blue')
    for i,x in enumerate((-18,-10,-2)):
        r.counter('TicketWindow',x,-12.8,7.3,'blue',3.45)
        r.box('TicketFrame',(x,6.1,-13),(7.25,4.8,.19),'metal')
        r.box('TicketGlazing',(x,6.37,-12.86),(6.82,3.9,.08),'glass')
        r.sign('Cash'+str(i+1),'КАССА  0'+str(i+1),x,8.8,-12.8,6.9,1,'navy')
    r.counter('PassportDesk',14,-8.4,13,'oak');r.screen('PassportTerminal',11,4.7,-8.4)
    r.sign('Passport','ПАСПОРТНЫЙ СТОЛ',14,7.8,-10.3,14.8,1.8,'navy')
    r.box('PhotoBackdrop',(21,4,-1),(5.2,8,.25),'blue',True);r.mark('Photo',20,1.8)
    r.sign('Departures','САМАРА   •   ОТПРАВЛЕНИЕ\n08:40   СЫЗРАНЬ      2\n09:15   ТОЛЬЯТТИ      1',-3,11.9,-16.5,20,4.3,'navy')
    for i in range(3):
        r.box('DocumentTray',(16.7,3.84+i*.24,-8.3),(2.2,.12,1.2),'metal')
        r.box('Form',(16.7,3.92+i*.24,-8.3),(1.65,.05,.95),'cream')
    for x in (8.1,19.9): r.box('PassportHeaderPost',(x,5.65,-10.3),(.14,4.2,.16),'metal')
    r.box('PhotoCamera',(18.5,5.25,.2),(1.1,.68,.67),'navy')
    r.box('PhotoStand',(18.5,2.45,.2),(.20,4.9,.20),'metal')
    r.mark('Passport',14,-5.5);r.eye=((15,5.5,5),(13,5,-9))

def bank():
    r=Room('Bank','Сбор',41,30,13);r.shell()
    r.sign('Sbor','Сбор',0,9.3,-14.5,14.4,3.1,'teal','sbor')
    for i,x in enumerate((-12,0,12)):
        r.counter('Window'+str(i),x,-7.7,10.3,'teal')
        r.box('TellerWing',(x-5,5.4,-7.8),(.18,3.4,2.7),'glass')
        r.screen('Monitor',x+2.8,4.6,-8.1)
        r.sign('Number'+str(i),'0'+str(i+1),x,6.8,-9.3,2.1,1.25,'teal')
    for x in (-13,-7,8,14):r.seat('Waiting',x,7.4,3.9,'teal')
    r.box('ATMCase',(-16.8,3.15,0),(4.7,6.3,2.8),'teal',True)
    r.screen('ATMDisplay',-16.8,4.1,1.44,2.9,1.8)
    r.box('ATMKeypad',(-16.8,2.85,1.58),(1.55,.17,.58),'metal')
    r.box('Receipt',(-16.8,2.2,1.47),(1.8,.18,.09),'navy')
    r.sign('QueueBoard','ЭЛЕКТРОННАЯ ОЧЕРЕДЬ',10,8.9,-12.8,8.2,1.6,'navy')
    for x in (-12,0,12):
        r.box('Tray',(x-.7,3.84,-6.8),(2.45,.13,.67),'metal')
        r.box('FormPad',(x-3,3.82,-7.1),(1.3,.1,.9),'cream')
        r.box('NumberStem',(x,5.2,-9.35),(.15,2.9,.15),'metal')
    r.box('TicketKiosk',(-7,2.5,-3.1),(1.9,5,1.35),'teal',True)
    r.box('TicketScreen',(-7,4.13,-2.39),(1.45,1.1,.1),'navy')
    r.box('TicketSlot',(-7,3.10,-2.39),(1.02,.14,.1),'metal')
    r.box('Ticket',(-7,2.98,-2.25),(.65,.19,.08),'cream')
    r.mark('Bank',-11,-4.4);r.mark('BankOperator',1,-4.4);r.mark('ATM',-16.8,3.4)
    r.eye=((8,5.5,6),(0,4.8,-8))

def phones():
    r=Room('PhoneShop','Связист',35,29,12);r.shell()
    r.sign('Svyazist','Связист',0,9.5,-13.8,13.3,2.5,'blue','svyazist')
    for i,(x,brand,art) in enumerate([(-11,'Onsong','onsong'),(-2,'YouPhone','youphone'),(8,'Gukol Pixi','pixi')]):
        r.counter('DisplayCase',x,-7,7.6,'cream',2.65)
        r.box('GlassShelf',(x,3.9,-7),(7.6,.16,2.7),'glass')
        for dx in (-3.4,3.4):r.box('Pillar',(x+dx,3.4,-7.9),(.14,1.5,.14),'metal')
        r.sign(art,brand,x,6.9,-9.3,7.3,1.55,'blue',art)
        for j in (-1,0,1):
            r.box('PhoneBody',(x+j*1.8,4.65,-7),(.86,1.46,.14),'navy')
            r.box('PhoneScreen',(x+j*1.8,4.65,-6.91),(.72,1.25,.025),('blue','teal','apricot')[(i+j)%3])
            r.box('PhonePlinth',(x+j*1.8,4.05,-7),(1,.23,.75),'metal')
    r.counter('Checkout',10,5,7.8,'blue');r.screen('Till',11,4.65,5)
    for i,x in enumerate((-11,-2,8)):
        r.box('StandHeader',(x,5.3,-9.4),(.18,3.2,.18),'metal')
        for j in (-1,0,1):
            r.box('CameraLens',(x+j*1.8,5.18,-6.89),(.09,.09,.025),'navy')
            r.box('DisplayCard',(x+j*1.8,4.04,-6.15),(.79,.06,.45),'cream')
            r.box('LabelStripe',(x+j*1.8,4.08,-6.15),(.48,.01,.08),'navy')
    r.mark('PhoneShop',10,8);r.eye=((-9,5.5,3),(-7,4.9,-7))

def pizza():
    r=Room('Pizzeria','Дудо Пицца',42,35,13);r.shell()
    for x in (-15,-6):
        for z in (0,8):
            r.table('DiningTable',x,z,4.8,3.3)
            r.seat('Bench',x,z-2.5,4.3,'apricot')
            r.box('Stool',(x,1.8,z+2.5),(3.8,.4,1.8),'apricot',True)
            r.box('StoolBase',(x,.85,z+2.5),(2.7,1.7,1.1),'oak')
    r.counter('CashDesk',4,-6,8,'apricot');r.screen('Till',2.3,4.7,-6)
    r.counter('CourierWindow',14,-6,9,'teal')
    r.sign('Dudo','Дудо Пицца',-9,9,-16.7,15.5,3.05,'apricot','dudo')
    r.sign('Dispatch','ВЫДАЧА КУРЬЕРАМ',13.2,7,-7.8,11,1.5,'apricot')
    for x in (1,7):
        r.counter('KitchenBench',x,-13.4,5.6,'metal')
        r.box('PizzaOven',(x,4.8,-13.4),(5.3,2.25,2.65),'metal',True)
        r.box('OvenDoor',(x,4.8,-12.04),(4.35,.91,.1),'navy')
    for y in (1.5,3.8,6.1):
        r.box('DispatchRack',(16,y,-12.2),(6.3,.18,2.5),'metal',True)
        for j in range(3):r.box('PizzaBox',(16,y+.25+j*.35,-12.2),(3.6,.32,2.3),'card')
    for x in (10.1,17.9):r.box('DispatchPost',(x,5.15,-7.8),(.16,3.9,.16),'metal')
    r.box('ReceiptPrinter',(5.5,4.07,-6.22),(1.4,.65,.9),'navy')
    for i in range(3):
        r.box('OrderTicket',(11.8+i*1.05,5.7,-7.7),(.74,.75,.05),'cream')
    for x in (-15,-6):
        for z in (0,8):
            r.box('Napkins',(x,3.51,z),(.9,.58,.4),'red')
            r.box('NapkinFold',(x,3.87,z),(.62,.23,.25),'cream')
    r.mark('CourierLoading',14,-3.2);r.mark('Depot',5,-3.2);r.eye=((12,5.5,6),(12,4.3,-7))

def dorm():
    r=Room('Dormitory','Общежитие',49,32,11);r.shell()
    # Four street-facing bedroom doors along the same corridor. The rightmost is open.
    doorx=(-19,-8,3,15);left=-24.25
    for i,x in enumerate(doorx):
        edge=x-2.2;r.box('CorridorWall',((left+edge)/2,5.5,-1),(edge-left,11,.5),'plaster',True)
        r.door('RoomDoor'+str(i+1),x,-.68,4.4,8.4,i==3)
        r.box('Lintel',(x,9.8,-1),(4.4,2.4,.5),'plaster',True)
        r.sign('Room'+str(i+1),'10'+str(i+1),x,9.6,-.68,2.4,.82,'teal');left=x+2.2
    r.box('CorridorWall',((left+24.25)/2,5.5,-1),(24.25-left,11,.5),'plaster',True)
    r.box('RoomPartition',(8.2,5.4,-8.4),(.4,10.8,14.3),'plaster',True)
    r.box('BedFrame',(19,1.1,-9.5),(5,2.2,8.5),'oak',True)
    r.box('Linen',(19,2.35,-9.5),(4.9,.42,8.35),'cream')
    r.box('Blanket',(19,2.62,-8.3),(4.78,.15,5.7),'teal')
    r.box('Pillow',(19,2.7,-12.5),(3.5,.55,1.55),'cream')
    r.table('StudyDesk',11.5,-12,4.9,2.9);r.seat('Chair',11.5,-9.5,2.1,'blue')
    r.box('Wardrobe',(22,4,-3.9),(3.45,8,2.5),'oak',True)
    r.box('Knob',(22,3.8,-2.58),(.24,.55,.12),'metal')
    r.sign('Kitchen','ОБЩАЯ КУХНЯ',-14,7.4,15.4,10,1.6,'teal')
    r.counter('Kitchen',-15,13,14,'oak',3.45);r.box('Hob',(-17,3.72,13),(4.1,.15,2.15),'navy')
    for x in (-18,-16):
        for z in (12.5,13.4):r.box('Hotplate',(x,3.83,z),(.8,.06,.6),'metal')
    r.box('Sink',(-10.7,3.72,13),(2.6,.14,1.8),'metal');r.box('Fridge',(-22,3.6,11),(3.5,7.2,3),'cream',True)
    for i in range(3):r.box('Textbook',(11.1+i*.42,3.55,-12),(.37,.88,.63),('blue','apricot','teal')[i])
    r.box('DeskLampStem',(13.2,3.84,-12.3),(.13,1.5,.13),'metal')
    r.box('DeskLampShade',(13.2,4.65,-12.3),(1.05,.26,.7),'cream')
    r.mark('Housing',15.4,-6.5);r.eye=((15,5.5,.2),(18,3.5,-10))

def workshop():
    r=Room('Workshop','Учебный цех',46,34,14);r.shell()
    for i,x in enumerate((-16,-6,4)):
        r.box('MachineFoot',(x,.55,-8),(6,1.1,4.3),'navy',True)
        r.box('Lathe',(x,2.05,-8),(5.7,2.25,3.3),'teal',True)
        r.box('Bedway',(x,3.35,-8),(5.5,.35,1.35),'metal')
        r.box('Headstock',(x-2,4.15,-8),(1.4,1.6,2.2),'teal')
        r.box('Chuck',(x-.95,4.15,-8),(.65,1.04,1.04),'metal',shape='Cylinder')
        r.box('Tailstock',(x+1.7,3.95,-8),(1.05,.95,1.4),'apricot')
        r.box('ControlPanel',(x,2.35,-6.28),(2,.9,.16),'cream')
        for j,m in enumerate(('red','teal','navy')):r.box('Button',(x-.5+j*.5,2.4,-6.15),(.23,.23,.12),m)
    for x in (-15,-4):r.table('Workbench',x,5,8,3.4,3.45)
    r.table('ForemanDesk',15,-7,8,4);r.screen('TimeClock',16.5,4.15,-7)
    r.sign('Workshop','УЧЕБНЫЙ ЦЕХ',0,10,-16.5,18,2.7,'teal','civic_factory')
    r.sign('Foreman','МАСТЕР СМЕНЫ',15,6.9,-10.5,9.4,1.5,'navy')
    for x in (-15,-4):
        r.box('BenchVise',(x-2.8,3.94,4.6),(1.5,.7,.9),'blue')
        r.box('ViseJaw',(x-2.8,4.36,4.6),(1.3,.19,.48),'metal')
        for j in range(3):r.box('Spanner',(x+.4+j*.51,3.63,5.2),(.18,.08,1.25),'metal')
    for i in range(3):r.box('ShiftSheet',(13.6,3.23+i*.045,-7),(1.6,.04,.98),'cream')
    r.mark('Factory',15,-3.7)
    for id,x,z in [('SortA',-16,-4.4),('SortB',-6,-4.4),('Blank',4,-4.4),('Fold',-15,7.6),('Seal',-4,7.6),('Dispatch',13,5.5)]:r.mark(id,x,z)
    r.eye=((-9,5.5,2),(-10,3.6,-9))

for recipe in (station,bank,phones,pizza,dorm,workshop): recipe()
