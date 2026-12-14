"""Draw the place plan in world coordinates. Usage: python render_plan.py (Pillow)."""
from pathlib import Path
import json
from PIL import Image, ImageDraw, ImageFont

root = Path(__file__).resolve().parents[3]
network = json.loads((Path(__file__).with_name("network.json")).read_text())
img = Image.new("RGB", (1560, 1360), "#eeeada")
draw = ImageDraw.Draw(img)
fonts = Path("/System/Library/Fonts/Supplemental")

def font(size, bold=False):
    name = "Arial Bold.ttf" if bold else "Arial.ttf"
    try:
        return ImageFont.truetype(str(fonts / name), size)
    except OSError:
        return ImageFont.truetype("DejaVuSans.ttf", size)

def p(x, z):
    return round(175 + (x + 2300) * .25), round(145 + (z + 2800) * .25)

def label(x, z, s):
    at = p(x, z)
    draw.text(at, s, font=font(19, True), anchor="mm", fill="#263d34", stroke_width=3, stroke_fill="#eeeada")

draw.rectangle((0, 0, 1560, 115), fill="#243d33")
draw.text((48, 19), "Самара   /   план застройки", font=font(46, True), fill="#fff9ea")
draw.text((50, 81), "Привокзальный квартал и развитие города вдоль Волги", font=font(21), fill="#d5e8d7")
shore = network["shore"]
draw.polygon([p(*q) for q in shore["near"] + list(reversed(shore["far"]))], fill="#97c4cb")
for zone in [(-1539,-475,-171,475)]:
    draw.rectangle((*p(*zone[:2]), *p(*zone[2:])),fill="#d2c19a")
for s in network["streets"]:
    points=[p(*q) for q in s["points"]]
    width=max(2,round(sum(network["profiles"][s["profile"]])*.17))
    draw.line(points, fill="#9b9b8b", width=width+2)
    draw.line(points, fill="#fffdf3", width=width)
draw.line([p(network["tram"]["west"],-684),p(network["tram"]["east"],-684)],fill="#9d4b3b",width=4)
for x, _ in network["tram"]["stops"]:
    i,j=p(x,-684)
    draw.ellipse((i-4,j-4,i+4,j+4), fill="#fff6d3", outline="#973f31",width=2)
lots=Path(__file__).with_name("districts.json")
if lots.exists():
    for zone in json.loads(lots.read_text())["districts"]:
        for b in zone["objects"]:
            if "corners" in b:
                draw.polygon([p(*q) for q in b["corners"]],fill="#b9ac96",outline="#938571")
for x,z,name in [(-790,-120,"Вокзал"),(-1400,-1740,"В О Л Г А"),(810,-2520,"Заречье"),(-650,-1170,"Набережная"),(1890,-1315,"Пляж"),(405,-360,"Старая Самара"),(1350,-115,"Деловой"),(2130,-540,"Депо и цеха"),(-1730,1070,"Частный сектор"),(-580,803,"Автошкола"),(388,685,"Сиреневый двор"),(886,1088,"Тополя"),(1560,1120,"Новый квартал")]:
    label(x,z,name)
draw.line((50,1254,1510,1254),fill="#b1ad98",width=2)
draw.text((50,1280),"Охра — квартал владельца     •     Терракотовая линия — трамвай, 9 остановок",font=font(21),fill="#243d33")
draw.text((50,1314),"Север сверху    ·    1 деление = 500 stud",font=font(18),fill="#506251")
draw.line((1270,1300,1395,1300),fill="#243d33",width=4)
for x in [1270,1395]:
    draw.line((x,1293,x,1307),fill="#243d33",width=3)
img.save(root / "docs/images/city-v3/plan.png")
