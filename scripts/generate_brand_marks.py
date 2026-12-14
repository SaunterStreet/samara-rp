# -*- coding: utf-8 -*-
"""Original SVG exports; names/palettes/mark types come from runtime Brands.luau."""
import re
from html import escape
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
source = (ROOT / "src/shared/world/Brands.luau").read_text()
pattern = r'(\w+) = \{\s*Name = "([^"]+)",\s*Tagline = "([^"]+)",\s*Color = Color3.fromRGB\((\d+), (\d+), (\d+)\),\s*Mark = "([^"]+)"'
brands = re.findall(pattern, source)
assert len(brands) == 14, "Review parser when changing the brand schema"
WHITE = "#F8F1DA"


def word(value, x, y, size, fill, weight=700, family="sans-serif", anchor="start"):
    return (f'<text x="{x}" y="{y}" font-family="{family}" font-size="{size}" '
            f'font-weight="{weight}" fill="{fill}" text-anchor="{anchor}">{escape(value)}</text>')


def plate(x, y, w, h, fill):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill}"/>'


for name,title,tagline,red,green,blue,mark in brands:
    color = f"#{int(red):02X}{int(green):02X}{int(blue):02X}"
    paper, ink = "#F6EFDB", "#1D2B31"
    if name in ("Pizza", "Courier"):
        design = plate(0,0,1200,180,paper)+plate(0,170,1200,10,color)+plate(25,20,140,140,color)
        design += word("Л",95,126,105,paper,anchor="middle")
        design += word(title,210,104,59,ink)+word("ПИЦЦЕРИЯ / ДОСТАВКА",210,150,24,color)
    elif name == "Market":
        design = plate(0,0,1200,180,paper)+plate(20,15,150,150,color)
        design += word("6",95,137,126,paper,anchor="middle")
        design += word(title,220,107,64,color)+word("МАГАЗИН У ДОМА",220,153,25,ink)
    elif name == "Magnolia":
        design = plate(0,0,1200,180,color)+plate(20,171,1160,5,"#EDC26F")
        design += word(title,600,106,68,paper,500,anchor="middle")
        design += word("СУПЕРМАРКЕТ",600,153,27,"#EDC26F",anchor="middle")
    elif name == "Electronics":
        design = plate(0,0,1200,180,ink)
        for x in (25,1165):design += plate(x,23,8,135,color)
        design += word(title,600,105,65,"#8ED9DF",anchor="middle")+word("ТЕХНИКА / СЕРВИС",600,152,24,paper,anchor="middle")
    elif name == "Burger":
        design = plate(0,0,1200,180,"#E8B94F")+plate(20,15,1160,115,color)
        design += word(title,600,102,68,paper,900,anchor="middle")+word("БУРГЕРЫ / ОБЕДЫ",600,163,24,ink,anchor="middle")
    elif name == "Bank":
        design = plate(0,0,1200,180,paper)
        for i in range(3):design += plate(40+i*25,60-i*10,10,80+i*10,"#AE874C")
        design += word(title,650,119,67,color,500,anchor="middle")
    elif name == "Bakery":
        design = "".join(plate(0,i*45,1200,41,f"rgb({126+i*5},{91+i*3},55)")for i in range(4))
        design += word(title,600,107,68,paper,700,"serif","middle")+word("ПЕКАРНЯ / КОФЕ",600,157,25,paper,anchor="middle")
    elif name in ("Mall","LocalMall"):
        design = "".join(plate(x,85,8,95,ink)for x in (160,1040))
        design += word(title,600,96,78,color,900,anchor="middle")
        design += word("ТОРГОВЫЙ ЦЕНТР" if name=="Mall" else "РАЙОННЫЙ ТОРГОВЫЙ ДОМ",600,146,27,ink,anchor="middle")
    elif name == "Pharmacy":
        design = plate(0,0,1200,180,paper)+plate(62,35,26,110,color)+plate(20,77,110,26,color)
        design += word(title,665,119,64,color,anchor="middle")
    elif name == "Auto":
        design = plate(0,0,1200,180,ink)+plate(25,20,7,140,paper)+plate(1168,20,7,140,paper)
        design += word(title,600,118,76,paper,500,anchor="middle")
    elif name == "Factory":
        design = plate(0,0,1200,180,color)
        for x in(20,1170):
            for y in(20,150):design+=plate(x,y,10,10,ink)
        design += word(title,600,100,53,paper,anchor="middle")+word("ПРИЁМНАЯ / ПРОИЗВОДСТВО",600,153,25,paper,anchor="middle")
    elif name == "School":
        design = plate(0,0,1200,180,paper)+plate(20,20,140,140,color)+word("B",90,130,115,paper,anchor="middle")
        design += word(title,660,102,68,ink,anchor="middle")+word("ТЕОРИЯ / ПРАКТИКА",660,151,25,color,anchor="middle")
    else:
        design = plate(0,0,1200,180,color)+word(title,600,100,62,paper,anchor="middle")+word(tagline,600,151,25,paper,anchor="middle")
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="180" viewBox="0 0 1200 180">'
           '<title>'+escape(title)+' — original identity study</title>'+design+'</svg>\n')
    (ROOT / f"assets/branding/{name}.svg").write_text(svg)
print(f"Generated {len(brands)} distinct original brand studies from Brands.luau")
