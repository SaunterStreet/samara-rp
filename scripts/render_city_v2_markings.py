#!/usr/bin/env python3
"""Original transparent road paint, applied to the road itself as Decals."""
from pathlib import Path
import struct
import zlib


class Image:
    def __init__(self):
        self.pixels = bytearray(512 * 1024 * 4)

    def rectangle(self, bounds, fill=None, outline=None, width=1):
        x1, y1, x2, y2 = bounds
        for y in range(max(0, y1), min(1024, y2+1)):
            for x in range(max(0, x1), min(512, x2+1)):
                color = fill if fill else outline if min(x-x1, x2-x, y-y1, y2-y) < width else None
                if color:
                    index = 4 * (y * 512 + x)
                    self.pixels[index:index+4] = bytes(color)

    def ellipse(self, bounds, fill):
        x1, y1, x2, y2 = bounds
        for y in range(y1, y2+1):
            for x in range(x1, x2+1):
                if ((x-(x1+x2)/2)/((x2-x1)/2))**2 + ((y-(y1+y2)/2)/((y2-y1)/2))**2 <= 1:
                    index = 4 * (y * 512 + x)
                    self.pixels[index:index+4] = bytes(fill)

    def save(self, path):
        def chunk(kind, data):
            return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind+data))
        raw = b''.join(b'\0'+self.pixels[y*2048:(y+1)*2048] for y in range(1024))
        path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR', struct.pack('>2I5B', 512, 1024, 8, 6, 0, 0, 0))+chunk(b'IDAT', zlib.compress(raw, 9))+chunk(b'IEND', b''))

OUT = Path(__file__).resolve().parents[1] / 'assets/city-v2'
OUT.mkdir(exist_ok=True)
WHITE = (239, 235, 214, 255)
for name in ['a0', 's1', 'bay', 'parking']:
    im = Image()
    d = im
    if name == 'a0':
        for x in [18, 494]:
            d.rectangle((x-2, 0, x+2, 1023), fill=WHITE)
        for y in range(20, 1024, 104):
            d.rectangle((252, y, 260, y+56), fill=WHITE)
    elif name == 's1':
        for y in range(0, 1024, 120):
            d.rectangle((252, y, 260, y+68), fill=WHITE)
        d.rectangle((256, 894, 511, 906), fill=WHITE)
        for x in range(24, 512, 68):
            d.rectangle((x, 944, x+34, 1008), fill=WHITE)
    elif name == 'bay':
        for y in range(20, 1024, 100):
            d.rectangle((8, y, 16, y+50), fill=(239, 195, 67, 255))
        # Bus pictogram, no branding or words.
        d.rectangle((124, 390, 388, 650), outline=WHITE, width=10)
        d.rectangle((150, 420, 362, 510), outline=WHITE, width=8)
        d.ellipse((153, 594, 185, 626), fill=WHITE)
        d.ellipse((327, 594, 359, 626), fill=WHITE)
    else:
        for y in [36, 340, 660, 984]:
            d.rectangle((100, y, 488, y+7), fill=WHITE)
        d.rectangle((480, 36, 488, 991), fill=WHITE)
    im.save(OUT / f'markings-{name}.png')
