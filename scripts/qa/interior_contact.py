"""Assemble the shipped review sheet from all authored rooms or one complete Play run."""

import argparse
import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/interiors"))
from quarter import district_rooms


def assemble(inputs, native, expected_doors=None):
    rooms = list(district_rooms().values())
    if native:
        records = {}
        for line in (inputs / "results.ndjson").read_text().splitlines():
            row = json.loads(line)
            records[row["door"]] = row
        assert all(row.get("entry") and row.get("exit") for row in records.values()), "Unverified return"
        if expected_doors is not None:
            assert len(records) == expected_doors, f"Found {len(records)} doors; expected {expected_doors}"
        assert {r["room"] for r in records.values()} == {r.id for r in rooms}, "Missing Play receipt"
        assert len({r["studio"] for r in records.values()}) == 1, "Different Studio sessions"
    suffixes = (".jpg", "-eye.jpg") if native else (".png",)
    frames = {}
    for room in rooms:
        for suffix in suffixes:
            with Image.open(inputs / (room.id + suffix)) as shot:
                frame = shot.convert("RGB")
                frames[room.id, suffix] = frame
    width, height = (440, 248) if native else (400, 226)
    gap = 4
    columns = 2 if native else 3
    block_w = len(suffixes)*width + (len(suffixes)-1)*gap
    block_h = height + 31
    top = 50
    canvas = Image.new("RGB", (columns*(block_w+gap)-gap, top+math.ceil(len(rooms)/columns)*(block_h+gap)), "#202629")
    font_file = str(next((ROOT / "assets/sources/fonts/rubik").glob("*.ttf")))
    title_font = ImageFont.truetype(font_file, 23)
    label_font = ImageFont.truetype(font_file, 17)
    draw = ImageDraw.Draw(canvas)
    title = "Studio Play · после входа и второй вид интерьера" if native else "Планировки · предварительный рендер с высоты глаз"
    draw.text((10, 11), f"{len(rooms)} интерьера  |  {title}", font=title_font, fill="white")
    for i, room in enumerate(rooms):
        x, y = i%columns*(block_w+gap), top+i//columns*(block_h+gap)
        for j, suffix in enumerate(suffixes):
            frame = ImageOps.contain(frames[room.id, suffix], (width,height), Image.Resampling.LANCZOS)
            canvas.paste(frame, (x+j*(width+gap)+(width-frame.width)//2, y+(height-frame.height)//2))
        draw.text((x+9,y+height+4), room.title, font=label_font, fill="white")
    output = ROOT / "docs/images/city-v3" / ("interiors-native.jpg" if native else "interiors-layouts.jpg")
    canvas.save(output, quality=90, optimize=True)
    print(f"{output}: {len(rooms)} rooms, {len(frames)} images")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inputs", type=Path)
    parser.add_argument("--native", action="store_true", help="Require two Studio photos and a completed door receipt per room")
    parser.add_argument("--expected-doors", type=int, help="Require this many distinct addresses in the Play receipts")
    args = parser.parse_args()
    assemble(args.inputs, args.native, args.expected_doors)
