"""Rojo templates use the same stud coordinates, furniture, signs and colliders as Blender."""
import math
import xml.etree.ElementTree as ET
from finishes import ROOT,ROBLOX,rgb
from quarter import SWATCHES, district_rooms
from panels import draw as draw_panel

def write():
    tree=ET.Element('roblox',version='4');serial=0
    def item(parent,cls,name):
        nonlocal serial
        serial+=1;node=ET.SubElement(parent,'Item',{'class':cls,'referent':'RBX'+str(serial)})
        props=ET.SubElement(node,'Properties');ET.SubElement(props,'string',name='Name').text=name
        return node,props
    def prop(props,kind,name,value):
        node=ET.SubElement(props,kind,name=name)
        if isinstance(value,dict):
            for k,v in value.items():ET.SubElement(node,k).text=str(v)
        else:node.text=str(value).lower() if isinstance(value,bool) else str(value)
    def brand_icon(surface, art, aspect):
        from PIL import Image
        logo=ROOT/'assets/branding/v3'/(str(art)+'_logo.png')
        if not logo.exists():return 0
        # Convert the actual flat brand mark to a small set of opaque rectangles.
        # This native SurfaceGui needs no marketplace texture ID.
        image=Image.open(logo).convert('RGBA').resize((32,32),Image.Resampling.NEAREST)
        alpha=image.getchannel('A');palette=image.convert('RGB').quantize(colors=5).convert('RGB')
        rects=[];active={}
        for y in range(32):
            row={};x=0
            while x<32:
                if alpha.getpixel((x,y))<128:x+=1;continue
                c=palette.getpixel((x,y));end=x+1
                while end<32 and alpha.getpixel((end,y))>=128 and palette.getpixel((end,y))==c:end+=1
                k=(x,end,c)
                if k in active:idx=active[k];rects[idx][3]=y+1
                else:idx=len(rects);rects.append([x,y,end,y+1,c])
                row[k]=idx;x=end
            active=row
        span=min(.28,.84/aspect)
        for x,y,r,b,c in rects:
            _,pp=item(surface,'Frame','Brand')
            prop(pp,'UDim2','Position',dict(XS=.03+x/32*span,XO=0,YS=.08+y/32*.84,YO=0))
            prop(pp,'UDim2','Size',dict(XS=(r-x)/32*span,XO=0,YS=(b-y)/32*.84,YO=0))
            prop(pp,'int','BorderSizePixel',0);prop(pp,'Color3','BackgroundColor3',dict(zip('RGB',(v/255 for v in c))))
        return .05+span

    folder,_=item(tree,'Folder','Interiors')
    for room in district_rooms().values():
        model,mp=item(folder,'Model',room.id)
        version,vp=item(model,'IntValue','QuarterInterior')
        prop(vp,'int64','Value',4)
        fixtures,fp=item(model,'Folder','PaletteSlots')
        targets=[]
        def part(n,pos,size,mat='cream',solid=False,yaw=0,invisible=False,shape='Block',parent=None):
            node,p=item(parent if parent is not None else model,'Part',n);a=math.radians(yaw);c,s=math.cos(a),math.sin(a)
            rotation=(c,0,s,0,1,0,-s,0,c)
            if shape=='UprightCylinder':
                rotation=(0,-c,s,1,0,0,0,s,c)
                size=(size[1],size[0],size[2])
            cf=dict(zip(('X','Y','Z'),pos));cf.update(dict(zip(('R00','R01','R02','R10','R11','R12','R20','R21','R22'),rotation)))
            prop(p,'CoordinateFrame','CFrame',cf);prop(p,'Vector3','size',dict(zip('XYZ',size)))
            for nm,val in [('Anchored',True),('CanCollide',solid),('CanTouch',False),('CanQuery',solid)]:prop(p,'bool',nm,val)
            prop(p,'float','Transparency',1 if invisible else .28 if mat=='glass' else 0)
            swatch=bytes.fromhex(SWATCHES[mat][0]) if mat in SWATCHES else bytes(rgb(mat))
            prop(p,'Color3uint8','Color3uint8',(255<<24)+int.from_bytes(swatch,'big'))
            prop(p,'token','Material',SWATCHES[mat][1] if mat in SWATCHES else ROBLOX.get(mat,272));prop(p,'token','shape',{'Cylinder':2,'UprightCylinder':2,'Ball':0}.get(shape,1))
            return node
        origin=part('Origin',(0,0,0),(.2,.2,.2),invisible=True);prop(mp,'Ref','PrimaryPart',origin.attrib['referent'])
        for marker,at in room.markers.items():part(marker,at['position'],(.5,.5,.5),yaw=at['yaw'],invisible=True)
        for i,d in enumerate(room.pieces):
            m=d['mat'];label=isinstance(m,tuple)
            parent=None
            if 'socket' in d:
                parent,gp=item(fixtures,'Model',d['socket'])
                targets.append(parent)
            elif 'fallback' in d:
                parent=targets[d['fallback']]
            node=part(('SignFace_' if label else 'Fixture_')+d['key']+'_'+str(i),d['pos'],d['size'],m[3] if label else m,d['solid'],d['yaw'],d.get('invisible',False),shape=d['shape'],parent=parent)
            if 'socket' in d:
                prop(gp,'Ref','PrimaryPart',node.attrib['referent'])
            if label:
                surf,sp=item(node,'SurfaceGui','Lettering');prop(sp,'token','Face',2) # Back = +Z
                prop(sp,'token','SizingMode',1);prop(sp,'float','PixelsPerStud',48)
                text,tp=item(surf,'TextLabel','QueueBoard' if room.id=='Bank' and d['key']=='QueueBoard' else 'Caption')
                prop(tp,'string','Text',m[2]);prop(tp,'bool','TextScaled',True);prop(tp,'bool','TextWrapped',True)
                prop(tp,'float','BackgroundTransparency',1);prop(tp,'Color3','TextColor3',dict(R=1,G=.97,B=.87))
                offset=brand_icon(surf,m[4],d['size'][0]/d['size'][1]) if m[4] else 0
                prop(tp,'UDim2','Position',dict(XS=offset,XO=0,YS=0,YO=0))
                prop(tp,'UDim2','Size',dict(XS=1-offset,XO=0,YS=1,YO=0))
                font=ET.SubElement(tp,'Font',name='FontFace');family=ET.SubElement(font,'Family')
                ET.SubElement(family,'url').text='rbxasset://fonts/families/BuilderSans.json'
                ET.SubElement(font,'Weight').text='700';ET.SubElement(font,'Style').text='Normal'
            if 'panel' in d:
                draw_panel(node,item,prop,room.id,d['panel'],d['size'][0],d['size'][1])
            if 'weave' in d:
                draw_panel(node,item,prop,room.id,d['weave'],d['size'][0],d['size'][2],True)
            if 'light' in d:
                radius,brightness,colour=d['light']
                light,lp=item(node,'PointLight','RoomLighting')
                prop(lp,'float','Range',radius);prop(lp,'float','Brightness',brightness)
                prop(lp,'Color3','Color',dict(zip('RGB',(v/255 for v in bytes.fromhex(SWATCHES[colour][0])))))
    path=ROOT/'assets/interiors/templates.rbxmx';path.parent.mkdir(parents=True,exist_ok=True)
    ET.ElementTree(tree).write(path,encoding='utf-8',xml_declaration=True)
if __name__=='__main__':write()
