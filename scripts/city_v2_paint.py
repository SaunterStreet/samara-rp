"""Rasterize deterministic road-paint Decals into shared 1024px atlases.

Each 128-stud chunk uses one 252px cell plus a two-pixel bleed gutter. No paint
parts, coplanar planes, SurfaceGuis, runtime drawing, or editable-image APIs.
"""
from pathlib import Path
import math
from PIL import Image,ImageDraw,ImageChops
from shapely.geometry import box,Polygon
from city_v2_geometry import polygons,merge

CELL=256
PAD=2
INNER=CELL-2*PAD
ACROSS=4
RES=CELL*ACROSS


def paint_atlases(chunks,markings,tile_size,out,root):
    asphalt=[c for c in chunks if c['id'].startswith('Asphalt/')]
    wear=Image.open(root/'assets/city-v2/road-wear.png').convert('RGBA').resize((INNER,INNER))
    images=[]
    for index,c in enumerate(asphalt):
        atlas=index//(ACROSS*ACROSS);slot=index%(ACROSS*ACROSS);col,row=slot%ACROSS,slot//ACROSS
        if atlas==len(images):images.append(Image.new('RGBA',(RES,RES)))
        ix,iz=c['tile'];x0,z0=ix*tile_size,iz*tile_size
        mask=markings.intersection(box(x0,z0,x0+tile_size,z0+tile_size))
        # Supersampling preserves a .6 stud lane stripe at oblique angles.
        super_image=Image.new('RGBA',(INNER*4,INNER*4));d=ImageDraw.Draw(super_image)
        def pixel(p):return ((p[0]-x0)/tile_size*INNER*4,(p[1]-z0)/tile_size*INNER*4)
        for poly in polygons(mask):
            d.polygon([pixel(p) for p in poly.exterior.coords],fill=(240,236,216,255))
            for ring in poly.interiors:d.polygon([pixel(p) for p in ring.coords],fill=(0,0,0,0))
        marks=super_image.resize((INNER,INNER),Image.Resampling.LANCZOS)
        tile=Image.new('RGBA',(INNER,INNER))
        if (ix*13+iz*7)%7==0:tile.alpha_composite(wear)
        tile.alpha_composite(marks)
        # Clip wear as well as lane paint. A Decal's projection rectangle is
        # larger than a curved CSG road: transparent pixels must own the gap.
        cover=merge([Polygon(t) for t in c['triangles']]).buffer(-.75)
        road_mask=Image.new('L',(INNER*4,INNER*4));rd=ImageDraw.Draw(road_mask)
        for poly in polygons(cover):
            rd.polygon([pixel(p) for p in poly.exterior.coords],fill=255)
            for ring in poly.interiors:rd.polygon([pixel(p) for p in ring.coords],fill=0)
        road_mask=road_mask.resize((INNER,INNER),Image.Resampling.LANCZOS)
        tile.putalpha(ImageChops.multiply(tile.getchannel('A'),road_mask))
        # Roblox Top Decal UV axes both run opposite to world X/Z.
        # Verified with four physical coloured corner markers on a CSG road.
        tile=tile.transpose(Image.Transpose.ROTATE_180)
        padded=Image.new('RGBA',(CELL,CELL));padded.paste(tile,(PAD,PAD))
        padded.paste(tile.crop((0,0,1,INNER)).resize((PAD,INNER)),(0,PAD))
        padded.paste(tile.crop((INNER-1,0,INNER,INNER)).resize((PAD,INNER)),(CELL-PAD,PAD))
        padded.paste(padded.crop((0,PAD,CELL,PAD+1)).resize((CELL,PAD)),(0,0))
        padded.paste(padded.crop((0,CELL-PAD-1,CELL,CELL-PAD)).resize((CELL,PAD)),(0,CELL-PAD))
        images[atlas].paste(padded,(col*CELL,row*CELL))
        c.pop('decal',None)
        c['paintAtlas']=dict(file=f'paint-{atlas:02d}.png',col=col,row=row,cell=CELL,pad=PAD,inner=INNER,res=RES,tileSize=tile_size,min=[x0,z0])
    files=[]
    for i,img in enumerate(images):
        name=f'paint-{i:02d}.png';img.save(out/name,optimize=True);files.append(name)
    return files
