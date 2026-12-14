#!/usr/bin/env python3
"""Offline ORIGINAL diagram/card/map artwork for the isolated UI V2 review.

Uses Pillow only. Does not read generated mesh modules or touch gameplay.
The AI icon atlas is copied intact; this renderer never edits it.
"""
import json
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/ui-v2"
NAVY = "#172B57"
FONT = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"


def font(n):
    return ImageFont.truetype(FONT, n)


def gradient(size, top, bottom):
    from PIL import ImageColor
    a, b = ImageColor.getrgb(top), ImageColor.getrgb(bottom)
    im = Image.new("RGB", size)
    d = ImageDraw.Draw(im)
    for y in range(size[1]):
        t = y / max(1, size[1] - 1)
        d.line((0, y, size[0], y), fill=tuple(round(u + (v-u)*t) for u,v in zip(a,b)))
    return im.convert("RGBA")


def map_art():
    data = json.loads((OUT / "map-data.json").read_text())
    span = max(data["Max"][i]-data["Min"][i] for i in range(2))
    lo = [(data["Min"][i]+data["Max"][i]-span)/2 for i in range(2)]
    n = 2048
    scale = n/span
    def point(x,z): return ((x-lo[0])*scale,(z-lo[1])*scale)
    im = Image.new("RGB",(n,n),"#123F59")
    d = ImageDraw.Draw(im)
    for r in data["Land"]:
        d.rectangle((*point(*r["Min"]),*point(*r["Max"])),fill="#202D35")
    for b in data["Buildings"]:
        x,z,w,h,yaw=b["X"],b["Z"],b["W"],b["D"],math.radians(b.get("Yaw",0))
        pts=[]
        for dx,dz in [(-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2)]:
            pts.append(point(x+dx*math.cos(yaw)+dz*math.sin(yaw),z-dx*math.sin(yaw)+dz*math.cos(yaw)))
        d.polygon(pts,fill="#3C4B52")
    for r in data["Roads"]:
        pts=[point(*p) for p in r["Points"]]
        if len(pts)<2:continue
        width=max(2,round((r.get("Width") or 14)*scale))
        d.line(pts,fill="#111D25",width=width+5,joint="curve")
        d.line(pts,fill="#748A94" if r.get("Pedestrian") else "#D4DEE1",width=width,joint="curve")
        if width>=24 and not r.get("Pedestrian"):
            d.line(pts,fill="#667D87",width=2,joint="curve")
    im.save(OUT/"city-map.png")
    (OUT/"map-transform.json").write_text(json.dumps(dict(Min=lo,Span=span,Pixels=n,Roads=len(data["Roads"]),Buildings=len(data["Buildings"])),indent=2)+"\n")


def cards():
    names=["Волга","Ночная Самара","Неон","Космос","Классика","Мрамор","Спорт","Лето","Север","Сад"]
    palettes=[("#1769CF","#39C5DF"),("#172343","#532F75"),("#181640","#C232BB"),("#171A4B","#6151AD"),("#142E4A","#263C4D"),("#E8E6F0","#B9CBE4"),("#2346A4","#07162F"),("#FFC14C","#FF866D"),("#103C50","#267E89"),("#165F58","#61AD8F")]
    w,h=512,320
    atlas=Image.new("RGBA",(w*5,h*2))
    for i,(name,(a,b)) in enumerate(zip(names,palettes)):
        im=gradient((w,h),a,b);d=ImageDraw.Draw(im,"RGBA");rng=random.Random(910+i)
        if i==0:
            for j in range(7):
                pts=[(x,170+j*26+math.sin(x/90+j*.4)*25)for x in range(-10,w+12,6)]
                d.line(pts,fill=(139,239,255,100+j*13),width=10)
        elif i==1:
            d.ellipse((380,25,442,87),fill=(255,220,150,255))
            for x in range(0,w,28):
                y=rng.randint(135,245);d.rounded_rectangle((x,y,x+25,h),radius=3,fill=(11,24,53,255))
                for xx in range(x+6,x+23,8):
                    for yy in range(y+12,h,19):
                        if rng.random()>.45:d.rectangle((xx,yy,xx+4,yy+8),fill=(255,215,126,235))
        elif i==2:
            for j in range(5):d.rounded_rectangle((145+j*30,-80+j*19,625+j*30,400+j*19),radius=38,outline=(65,247,237,150-j*20),width=9)
            d.line((30,250,190,170,325,230,490,128),fill=(255,113,225,235),width=5)
        elif i==3:
            for _ in range(70):
                x,y=rng.randrange(w),rng.randrange(h);r=rng.choice([1,2,3]);d.ellipse((x-r,y-r,x+r,y+r),fill=(238,240,255,235))
            d.ellipse((313,111,475,273),fill=(251,168,98,255));d.ellipse((285,160,499,224),outline=(255,216,161,220),width=9)
        elif i==4:
            for j in range(9):d.arc((270-j*13,-100-j*13,650+j*13,280+j*13),0,360,fill=(229,192,104,80),width=2)
            d.line((22,280,490,280),fill=(226,191,105,220),width=3)
        elif i==5:
            for j in range(12):
                pts=[(x,50+j*28+math.sin(x/85+j)*28)for x in range(-10,w+10,5)]
                d.line(pts,fill=(255,255,255,105),width=12);d.line([(x,y+3)for x,y in pts],fill=(100,131,175,85),width=2)
        elif i==6:
            for j,c in enumerate([(49,111,255,255),(255,194,61,255),(239,242,249,255)]):
                x=230+j*56;d.polygon([(x,-10),(x+35,-10),(x-95,330),(x-130,330)],fill=c)
            for yy in range(5):
                for xx in range(7):
                    if (xx+yy)%2==0:d.rectangle((365+xx*21,210+yy*21,386+xx*21,231+yy*21),fill=(234,242,255,100))
        elif i==7:
            d.ellipse((315,45,445,175),fill=(255,238,160,255))
            d.polygon([(0,260),(115,208),(260,240),(390,197),(512,237),(512,320),(0,320)],fill=(245,215,130,255))
            for x in range(25,520,60):d.arc((x,257,x+110,335),180,340,fill=(255,249,218,180),width=5)
        elif i==8:
            for j in range(8):
                pts=[(x,-10+j*35+math.sin(x/105+j*.18)*90)for x in range(-10,w+10,4)]
                d.line(pts,fill=(63,234,198,35+j*15),width=19)
        else:
            for _ in range(33):
                x,y=rng.randrange(260,520),rng.randrange(-10,330)
                d.ellipse((x-20,y-8,x+20,y+8),fill=(160,235,165,110));d.ellipse((x-8,y-20,x+8,y+20),fill=(160,235,165,110))
        (OUT/"cards").mkdir(exist_ok=True)
        im.save(OUT/"cards"/f"{i+1:02d}.png")
        atlas.alpha_composite(im,((i%5)*w,(i//5)*h))
    atlas.save(OUT/"card-designs.png")
    (OUT/"cards.json").write_text(json.dumps([dict(Id=i+1,Name=name,Ink=("#172B57"if i in [5,7]else"#FFFFFF"))for i,name in enumerate(names)],ensure_ascii=False,indent=2)+"\n")


def theory():
    # Vector-like educational diagrams, 2x oversampling. Road signs are not brands.
    S=2;w,h=512,320
    atlas=Image.new("RGBA",(w*5,h*2))
    for index in range(10):
        im=Image.new("RGBA",(w*S,h*S),"#E5F1FA");d=ImageDraw.Draw(im)
        def box(v,fill,outline=None,width=1,r=0):
            v=tuple(int(a*S)for a in v)
            if r:d.rounded_rectangle(v,fill=fill,outline=outline,width=width*S,radius=r*S)
            else:d.rectangle(v,fill=fill,outline=outline,width=width*S)
        def line(v,fill,width=2):d.line([(int(x*S),int(y*S))for x,y in v],fill=fill,width=width*S)
        def ellipse(v,fill,outline=None,width=1):d.ellipse(tuple(int(a*S)for a in v),fill=fill,outline=outline,width=width*S)
        def car(x,y,color="#2F6BFF",angle=0,ambulance=False):
            body=Image.new("RGBA",(70*S,110*S));cd=ImageDraw.Draw(body)
            cd.rounded_rectangle((10*S,10*S,60*S,100*S),radius=15*S,fill=color,outline=NAVY,width=3*S)
            cd.rounded_rectangle((18*S,28*S,52*S,50*S),radius=5*S,fill="#C9ECFF",outline=NAVY,width=2*S)
            cd.rounded_rectangle((18*S,70*S,52*S,84*S),radius=4*S,fill="#AACDE7")
            for xx in [5,57]:
                for yy in [29,75]:cd.rounded_rectangle((xx*S,yy*S,(xx+8)*S,(yy+18)*S),radius=3*S,fill=NAVY)
            cd.line((20*S,16*S,45*S,16*S),fill="#83B8FF",width=3*S)
            if ambulance:
                cd.rectangle((27*S,53*S,43*S,59*S),fill="#FF6E73");cd.rectangle((32*S,48*S,38*S,64*S),fill="#FF6E73")
                cd.rectangle((16*S,22*S,54*S,27*S),fill="#2F6BFF")
            body=body.rotate(angle,expand=True,resample=Image.Resampling.BICUBIC)
            im.alpha_composite(body,(int(x*S-body.width/2),int(y*S-body.height/2)))
        def arrow(x,y,color="#FFC23D"):
            d.polygon([(int(a*S),int(b*S))for a,b in [(x,y-20),(x-12,y),(x-4,y),(x-4,y+22),(x+4,y+22),(x+4,y),(x+12,y)]],fill=color)
        # consistent street frame
        box((0,0,512,320),"#C4DFD1")
        box((145,0,370,320),"#9DADB6")
        box((157,0,358,320),"#667B8B")
        line([(160,0),(160,320)],"#EAF2F4",3);line([(355,0),(355,320)],"#EAF2F4",3)
        for y in range(-10,320,52):box((254,y,258,y+24),"#E6ECEF")
        if index in [0,1,2,8]:
            for x in range(170,350,25):box((x,105,x+15,149),"#FFFFFF")
            box((267,172,348,179),"#FFFFFF")
        if index==0:
            car(305,236);arrow(306,190)
            box((405,52,411,210),NAVY);box((385,18,433,137),NAVY,r=13)
            for yy,c in [(39,"#FF786B"),(77,"#4E5664"),(115,"#4E5664")]:ellipse((396,yy-10,422,yy+16),c)
        elif index==1:
            car(305,239);ellipse((224,104,244,124),"#DDA57A");box((223,125,246,149),"#FFC23D",r=5)
            line([(229,146),(219,160)],NAVY,5);line([(241,146),(252,159)],NAVY,5)
        elif index==2:
            car(305,234);box((423,62,429,221),NAVY)
            cx,cy,r=426,54,34;points=[(int((cx+math.cos(math.pi/8+k*math.pi/4)*r)*S),int((cy+math.sin(math.pi/8+k*math.pi/4)*r)*S))for k in range(8)]
            d.polygon(points,fill="#F65F6B",outline="#FFFFFF",width=3*S)
            d.text((cx*S,cy*S),"STOP",font=font(17*S),anchor="mm",fill="white")
        elif index==3:
            box((0,75,512,203),"#667B8B");line([(0,80),(512,80)],"#FFFFFF",3);line([(0,198),(512,198)],"#FFFFFF",3)
            for x in range(5,512,50):box((x,137,x+25,140),"#F7EDBC")
            car(304,260);car(120,117,"#EF8B26",angle=-90)
            d.polygon([(405*S,230*S),(379*S,187*S),(431*S,187*S)],fill="white",outline="#E34D60",width=5*S)
            d.polygon([(79*S,47*S),(100*S,26*S),(121*S,47*S),(100*S,68*S)],fill="#FFC23D",outline="#FFFFFF",width=5*S)
        elif index==4:
            car(305,232);ellipse((330,184,345,199),"#FFC23D")
            line([(305,175),(305,95),(421,95)],"#FFC23D",7);d.polygon([(416*S,82*S),(438*S,95*S),(416*S,108*S)],fill="#FFC23D")
        elif index==5:
            box((0,0,512,320),"#DCEAFF");box((140,29,374,320),"#324D70",r=40)
            ellipse((214,53,302,141),"#F5C09E",NAVY,3);box((179,148,338,306),"#2F6BFF",NAVY,3,r=28)
            line([(334,130),(192,296)],"#172B57",21);box((226,231,265,268),"#FFC23D",NAVY,3,r=5)
        elif index==6:
            car(305,228)
            for x,y in [(14,34),(390,86),(10,207)]:
                box((x,y,x+98,y+85),"#F6E5B8",NAVY,2,r=6)
                for xx in [x+14,x+57]:
                    for yy in [y+12,y+45]:box((xx,yy,xx+24,yy+24),"#91BBCE",r=2)
            box((384,13,498,51),"#FFFFFF",NAVY,2,r=3);d.text((441*S,32*S),"САМАРА",font=font(17*S),anchor="mm",fill=NAVY)
        elif index==7:
            box((249,0,253,320),"#FFFFFF");box((260,0,264,320),"#FFFFFF")
            car(302,252);car(302,109,"#EF8B26");car(207,65,"#B5D1E5",180)
        elif index==8:
            car(304,126,"#EF8B26");car(304,262)
            line([(390,97),(446,153)],"#D44961",7);line([(446,97),(390,153)],"#D44961",7)
        else:
            car(305,104);car(305,248,"#F8FBFD",ambulance=True)
            for x in [258,353]:line([(x,205),(x-12,190)],"#2F6BFF",4)
            line([(337,76),(411,76),(411,121)],"#FFC23D",6)
        im=im.resize((w,h),Image.Resampling.LANCZOS)
        (OUT/"theory").mkdir(exist_ok=True)
        im.save(OUT/"theory"/f"{index+1:02d}.png")
        atlas.alpha_composite(im,((index%5)*w,(index//5)*h))
    atlas.save(OUT/"theory-scenes.png")


if __name__ == "__main__":
    map_art();cards();theory()
    print("Original map, ten card backgrounds, ten road diagrams rendered; icon atlas unchanged")
