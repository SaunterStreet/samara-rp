"""Check the shipped native rooms directly, including fallback furniture collision boxes."""
from collections import deque
from math import cos, sin, atan2, hypot, dist
from pathlib import Path
import xml.etree.ElementTree as ET

EXPECTED = {
    'Station': {'Passport', 'Photo'}, 'Bank': {'Bank','BankOperator','ATM'}, 'PhoneShop': {'PhoneShop'},
    'Pizzeria': {'Depot','CourierLoading'}, 'Dormitory': {'Housing'}, 'Workshop': {'Factory','SortA','SortB','Blank','Fold','Seal','Dispatch'},
    'ApartmentKhrushchev': set(), 'ApartmentPanel': set(), 'ApartmentModern': set(),
    'Cafe': set(), 'Grocery': set(), 'Dealer': {'Dealer','Show_volna','Show_yantar'},
    'Mechanic': {'Mechanic','Parts','Diagnostic','Repair'}, 'PostOffice': {'Postal','Sorting','Registry'},
    'Police': set(), 'Clinic': set(), 'DrivingSchool': {'School'},
    'DispatchOffice': {'WindowApproach','RestArea'}, 'YardOffice': {'ForemanApproach','ChangingArea'},
    'CityHall': {'ReceptionApproach','WritingArea'}, 'FuelShop': {'TillApproach','ShopAisle'},
    'FreightOffice': {'ReceivingApproach','SortingAisle'},
}

def name(item):
    return item.findtext("Properties/string[@name='Name']")

def vector(element, keys):
    return tuple(float(element.findtext(key)) for key in keys)

def verify(folder, verbose=True, *, detention=False):
    models={name(m):m for m in folder.findall("Item[@class='Model']")}
    if detention:
        cell = models.pop('Detention')
        parts = {name(p): p for p in cell.findall("Item[@class='Part']")}
        assert cell.findtext("Properties/Ref[@name='PrimaryPart']") == parts['Origin'].get('referent')
        assert {'Bounds', 'SpawnIn', 'YardWork', 'CotFrame', 'DayRoomFloor', 'YardPaving'} <= parts.keys()
        assert parts['YardWork'].find("Item[@class='ProximityPrompt']") is not None
        assert 'Exit' not in parts
    assert models.keys()==EXPECTED.keys(), ('interior list',models.keys() ^ EXPECTED.keys())
    for id,model in models.items():
        parts={name(p):p for p in model.findall("Item[@class='Part']")}
        assert model.findtext("Properties/Ref[@name='PrimaryPart']")==parts['Origin'].attrib['referent'],id
        assert len(model.findall(".//Item[@class='PointLight']"))>=3,id
        assert model.find(".//Item[@class='SurfaceGui']") is not None,id
        slots=next(i for i in model.findall("Item[@class='Folder']") if name(i)=='PaletteSlots')
        assert len(slots.findall("Item[@class='Model']"))>=1,id
        spawn=parts['SpawnIn'].find("Properties/CoordinateFrame[@name='CFrame']")
        exit_marker=parts['Exit'].find("Properties/CoordinateFrame[@name='CFrame']")
        sx,sy,sz=vector(spawn,'XYZ')
        ex,ey,ez=vector(exit_marker,'XYZ')
        toward_x,toward_z=ex-sx,ez-sz
        look_x,look_z=-float(spawn.findtext('R02')),-float(spawn.findtext('R22'))
        assert 2 < dist((sx,sy,sz),(ex,ey,ez)) < 9 and 3.4 < ey < 5.25,(id,'exit reach and handle height')
        assert (look_x*toward_x+look_z*toward_z)/hypot(toward_x,toward_z) > .94,(id,'exit behind spawn')
        if id.startswith('Apartment'):
            assert 'sofa_02' in (name(slot) for slot in slots.findall("Item[@class='Model']")),id
            names={name(i) for i in model.iter('Item')}
            assert {'WovenPattern','Inlay'} <= names,id
        obstacles=[];floor=None
        for part in model.iter('Item'):
            if part.get('class')!='Part':continue
            props=part.find('Properties')
            cf=props.find("CoordinateFrame[@name='CFrame']")
            x,y,z=vector(cf,'XYZ')
            w,h,d=vector(props.find("Vector3[@name='size']"),'XYZ')
            assert min(w,h,d)>0,(id,name(part),(w,h,d))
            if name(part).startswith('Fixture_Floor_'):floor=(w,d)
            if props.findtext("bool[@name='CanCollide']")!='true' or y+h/2<=.5 or y-h/2>=5.5:continue
            a=atan2(float(cf.findtext('R02')),float(cf.findtext('R00')))
            obstacles.append((x,z,cos(a),sin(a),w/2,d/2))
        assert floor,id
        # Conservative horizontal body radius with authored blocker yaw. Full counter
        # and furniture footprints block the path, including installed palette pieces.
        step=.5; body=.88
        solid=set()
        for ox,oz,c,s,rx,rz in obstacles:
            dx=abs(c)*rx+abs(s)*rz+body; dz=abs(s)*rx+abs(c)*rz+body
            for a in range(int((ox-dx)/step)-1, int((ox+dx)/step)+2):
                for b in range(int((oz-dz)/step)-1, int((oz+dz)/step)+2):
                    px,pz=a*step-ox,b*step-oz
                    if abs(c*px-s*pz)<rx+body and abs(s*px+c*pz)<rz+body:solid.add((a,b))
        def cell(key):
            cf=parts[key].find("Properties/CoordinateFrame[@name='CFrame']")
            return tuple(round(float(cf.findtext(k))/step) for k in 'XZ')
        w,d=floor
        queue=deque([cell('SpawnIn')]);seen=set()
        while queue:
            a,b=queue.popleft()
            if (a,b) in seen or (a,b) in solid or abs(a*step)>w/2-body or abs(b*step)>d/2-body:continue
            seen.add((a,b));queue.extend(((a+1,b),(a-1,b),(a,b+1),(a,b-1)))
        assert seen,(id,'spawn blocked')
        for key in EXPECTED[id] | {'Exit','SpawnIn'}:
            a,b=cell(key)
            assert any((a+i,b+j) in seen for i in range(-2,3) for j in range(-2,3) if i*i+j*j<=4),(id,key)
        if verbose:print(f'{id}: {len(seen)} reachable cells; {len(EXPECTED[id])+2} usable markers')

if __name__=='__main__':
    verify(ET.parse(Path(__file__).resolve().parents[2]/'assets/interiors/templates.rbxmx').getroot().find('Item'))
