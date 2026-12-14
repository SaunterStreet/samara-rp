#!/usr/bin/env python3
"""Original transparent asphalt repairs/cracks and solid road paint mask."""
from pathlib import Path
import random
from PIL import Image, ImageDraw, ImageFilter

ROOT=Path(__file__).resolve().parents[1]
out=ROOT/'assets/city-v2'
out.mkdir(exist_ok=True)
rng=random.Random(901)
image=Image.new('RGBA',(1024,1024))
draw=ImageDraw.Draw(image)
for cx,cy,rx,ry in [(260,300,140,95),(730,750,120,70)]:
    points=[]
    import math
    for i in range(16):
        t=i*math.tau/16;w=rng.uniform(.85,1.15)
        points.append((cx+math.cos(t)*rx*w,cy+math.sin(t)*ry*w))
    draw.polygon(points,fill=(49,52,54,95))
    draw.line(points+[points[0]],fill=(30,33,35,120),width=3)
for cx,cy in [(700,180),(140,780)]:
    x,y=cx,cy
    for _ in range(12):
        nx,ny=x+rng.randrange(-18,28),y+rng.randrange(10,25)
        draw.line((x,y,nx,ny),fill=(28,30,31,115),width=2)
        if rng.random()<.45:
            draw.line((x,y,x-rng.randrange(15,38),y+rng.randrange(10,30)),fill=(28,30,31,85),width=1)
        x,y=nx,ny
image.save(out/'road-wear.png')
Image.new('RGBA',(32,32),(239,235,214,255)).save(out/'road-white.png')
