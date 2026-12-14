"""Build readable contact sheets and compact measurements of captured native UI states."""

import argparse
import json
from collections import defaultdict
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


def make_sheets(source, destination):
    destination.mkdir(parents=True, exist_ok=True)
    groups = defaultdict(list)
    for path in sorted(source.glob("*.json")):
        data = json.loads(path.read_text())
        if "image" not in data:
            continue
        image = source / data["image"]
        if not image.is_file():
            raise ValueError(f"Missing native capture {image}")
        groups[data["device"], data["requestedLanguage"]].append((data, image))

    manifest = []
    font = ImageFont.load_default(size=21)
    for (device, language), rows in sorted(groups.items()):
        for start in range(0, len(rows), 8):
            page = rows[start:start + 8]
            sheet_name = f"{device}-{language}-{start // 8 + 1:02}.jpg"
            sheet = Image.new("RGB", (1280, 380 * ((len(page) + 1) // 2)), "#182b32")
            draw = ImageDraw.Draw(sheet)
            for index, (record, photo) in enumerate(page):
                with Image.open(photo) as image:
                    tile = image.convert("RGB")
                tile.thumbnail((630, 344), Image.Resampling.LANCZOS)
                x, y = (index % 2) * 640, (index // 2) * 380
                sheet.paste(tile, (x + (640 - tile.width) // 2, y + (350 - tile.height) // 2))
                caption = f"{record['case']} · {device} / {language.upper()} · {record['width']}×{record['height']}"
                draw.text((x + 8, y + 350), caption, font=font, fill="white")
                manifest.append({
                    "screen": record["case"], "device": device, "locale": language,
                    "viewport": [record["width"], record["height"]],
                    "safeArea": record.get("safeArea"), "touch": record["touch"],
                    "pseudo": record.get("pseudo", False), "photo": "full/" + photo.name,
                    "sheet": sheet_name,
                    **{key: record.get(key, []) for key in ("overflow", "glyphOverlaps", "smallControls", "smallText")},
                })
            sheet.save(destination / sheet_name, quality=90, optimize=True)

    (destination / "measurements.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=1) + "\n")
    print(f"{len(manifest)} captures, {len(groups)} device/language combinations")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=Path("build/ui_v3/screens"))
    parser.add_argument("--destination", type=Path, default=Path("docs/images/ui-v3/screens"))
    args = parser.parse_args()
    make_sheets(args.source, args.destination)
