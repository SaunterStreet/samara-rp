"""Seamless shared finishes and individual Russian sign faces for the district."""
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
DEST=ROOT/'assets/import_ready/30_interiors'
ART=ROOT/'assets/branding/polish'
COLORS={'terrazzo':'abb3b2','oak':'ae7949','plaster':'e3decf','tile':'a8bdb9','cream':'eee3cc','glass':'8dbabd','teal':'35756c','blue':'557da1','navy':'243a4b','apricot':'e79850','metal':'858e90','light':'fff0c5','red':'af493b','card':'bd9364'}
ROBLOX={'terrazzo':816,'oak':512,'plaster':816,'tile':272,'metal':1088,'glass':1568,'light':288} # Concrete, Wood, Brick, SmoothPlastic, Metal, Glass, Neon
def rgb(m):return tuple(bytes.fromhex(COLORS[m]))
def texture(key):
    return 'Interior_'+key+'.png'
def create_finishes():
    import numpy as np
    from PIL import Image,ImageDraw
    DEST.mkdir(parents=True,exist_ok=True)
    rng=np.random.default_rng(25916)
    y,x=np.mgrid[:512,:512];rad=2*np.pi/512
    for m in ('terrazzo','oak','plaster','tile','card'):
        noise=rng.normal(0,1.6,x.shape)
        if m=='oak':noise+=5*np.sin(32*rad*y+3*np.sin(rad*x))+2*np.sin(94*rad*y+2*np.cos(2*rad*x));noise[(y%128)<2]-=22
        if m=='plaster':noise+=1.8*np.sin(2*rad*x)*np.cos(3*rad*y)
        if m=='tile':noise+=np.where((x%128<3)|(y%128<3),-32,0)
        if m=='card':noise+=1.5*np.sin(32*rad*x)
        img=Image.fromarray(np.uint8(np.clip(np.array(rgb(m))+noise[:,:,None],0,255)))
        if m=='terrazzo':
            d=ImageDraw.Draw(img)
            for _ in range(2500):
                a,b=rng.integers(0,512,2);size=rng.integers(1,6)
                color=tuple(np.clip(np.array(rgb(m))+int(rng.integers(-45,45)),0,255))
                for ox in ([0,-512] if a+size>=512 else [0]):
                    for oy in ([0,-512] if b+size>=512 else [0]):
                        d.polygon([(a+ox,b+oy),(a+ox+size,b+oy+1),(a+ox+size//2,b+size+oy)],fill=color)
        img.save(DEST/texture(m))
def sign(room,key,size):
    from PIL import Image,ImageDraw,ImageFont,ImageOps
    _,id,label,bg,art=key
    dest=DEST/f'{room}__{id}.png'
    w=1024;h=max(96,min(1024,round(w*size[1]/size[0])))
    img=Image.new('RGB',(w,h),rgb(bg))
    source=ART/(str(art)+'_sign_face.png')
    if art and source.exists():
        face=Image.open(source).convert('RGBA')
        # Preserve the brand's aspect ratio and extend its edge colour to the board.
        back=face.getpixel((2,2))
        if back[3]>200:img.paste(back[:3],(0,0,w,h))
        face.thumbnail((w,h),Image.Resampling.LANCZOS);img.paste(face,((w-face.width)//2,(h-face.height)//2),face)
    else:
        d=ImageDraw.Draw(img);path=next((ROOT/'assets/sources/fonts/rubik').glob('*.ttf'))
        for px in range(min(h,160),8,-2):
            font=ImageFont.truetype(str(path),px)
            box=d.multiline_textbbox((0,0),label,font=font,spacing=4,align='center')
            if box[2]-box[0]<w*.91 and box[3]-box[1]<h*.78:break
        d.multiline_text(((w-box[2]-box[0])/2,(h-box[3]-box[1])/2),label,font=font,spacing=4,align='center',fill='#fff2d9')
    img.save(dest);return dest.name
