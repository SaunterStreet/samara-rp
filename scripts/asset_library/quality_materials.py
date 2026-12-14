# -*- coding: utf-8 -*-
"""Original surface atlas and UV authoring. No photographs or downloaded textures.

Blender writes the PNG used in the GLB and the exact same RGBA pixels for Roblox.
One shared, static 1024-square atlas; Zstandard only encodes the offline payload.
"""
import base64
import json
import hashlib
import math
from pathlib import Path
import shutil
import subprocess

import bpy

N = 1024
CELL = N // 4
SURFACES = [
    ('lime', (198, 185, 163)), ('brick', (145, 91, 67)),
    ('graphite', (43, 53, 56)), ('oak', (153, 115, 76)),
    ('porcelain', (226, 219, 202)), ('aggregate', (107, 115, 112)),
    ('tile', (186, 184, 172)), ('standing_seam', (66, 77, 80)),
    ('petrol', (51, 109, 105)), ('clay', (172, 82, 52)),
    ('tire', (31, 35, 38)), ('berry', (142, 57, 52)),
    ('aluminium', (158, 169, 167)), ('glazing', (82, 111, 120)),
    ('carton', (181, 149, 103)), ('white', (228, 229, 219)),
]
MAPPING = {
    'vehiclePaint': 15, 'retailAccent': 15, 'plaster': 0, 'warm': 0, 'cream': 4, 'brick': 1, 'brickLight': 1,
    'dark': 2, 'metal': 2, 'navy': 2, 'wood': 3, 'trunk': 3,
    'white': 15, 'ivoryStone': 4, 'panel': 5, 'panelDark': 5, 'stone': 5,
    'roof': 7, 'teal': 8, 'terracotta': 9, 'rubber': 10, 'red': 11,
    'silver': 12, 'glass': 13, 'glassLight': 13, 'stationBlue': 13,
    'stationBlueLight': 13, 'stationBlueDark': 13, 'stationCore': 2,
    'warmMetal': 3, 'yellow': 14, 'clockFace': 15, 'rocketWhite': 15,
    'rocketOrange': 9,
}


def build_atlas(root, materials):
    path = root / 'assets/textures'
    path.mkdir(exist_ok=True)
    raw = bytearray(N * N * 4)
    # Tileable low-contrast grain. Repeating microscopic detail compresses well;
    # broad architectural differences are modeled, not painted as fake geometry.
    for y in range(N):
        for x in range(N):
            tile = x // CELL + (y // CELL) * 4
            u, v = x % CELL, y % CELL
            _, base = SURFACES[tile]
            grain = (((u % 32) * 17 + (v % 32) * 29) % 13 - 6) * .38
            shade = grain
            if tile == 1:
                row = v // 32
                joint = v % 32 < 2 or (u + (row % 2) * 32) % 64 < 2
                shade += 32 if joint else ((u // 64 + row * 3) % 5 - 2) * 4
            elif tile == 3:
                shade += math.sin(u * .22 + math.sin(v * .025) * 2) * 6
                shade += math.sin(u * .7 + v * .01) * 2
            elif tile == 6:
                shade += -22 if u % 64 < 2 or v % 64 < 2 else 2
            elif tile == 7:
                shade += -18 if u % 64 < 3 else 7 if u % 64 < 6 else 0
            elif tile == 10:
                shade += -7 if (u + v // 12 * 3) % 24 < 3 else 2
            elif tile == 12:
                shade += ((v * 31) % 7 - 3) * .7
            elif tile == 13:
                shade += 8 * math.sin((u + v * .25) / 95) + (v / CELL - .5) * 14
            elif tile == 14:
                shade += -14 if u % 128 < 3 else 2
            elif tile == 5:
                shade += 8 if ((u % 43 - 17) ** 2 + (v % 41 - 13) ** 2) < 7 else 0
            i = (y * N + x) * 4
            raw[i:i + 4] = bytes([max(0, min(255, round(c + shade))) for c in base] + [255])
    def write_image(name, width, height, pixels):
        image = bpy.data.images.new(name, width=width, height=height, alpha=True)
        image.colorspace_settings.name = 'sRGB'
        image.pixels.foreach_set([c / 255 for c in pixels])
        image.filepath_raw = str(path / (name + '.png'))
        image.file_format = 'PNG'
        image.save()
        image.pack()
        zstd = shutil.which('zstd')
        if not zstd:
            raise RuntimeError('Free Zstandard CLI is required for texture export')
        stride = width * 4
        engine_raw = b''.join(pixels[y * stride:(y + 1) * stride] for y in range(height - 1, -1, -1))
        compressed = subprocess.run([zstd, '-q', '-c', '-9', '--stream-size=' + str(len(engine_raw))], input=engine_raw, capture_output=True, check=True).stdout
        data = dict(Name=name, Width=width, Height=height, Encoding='ZstdRGBA8',
                    RawSha256=hashlib.sha256(engine_raw).hexdigest(),
                    PngSha256=hashlib.sha256((path / (name + '.png')).read_bytes()).hexdigest(),
                    Pixels=base64.b64encode(compressed).decode())
        (path / (name + '.texture.json')).write_text(json.dumps(data, separators=(',', ':')))
        folder = root / 'src/server/world/textures'
        folder.mkdir(exist_ok=True)
        (folder / (name + '.luau')).write_text('--!strict\n\n-- Original Blender texture; regenerate with generate_visual_assets.py.\nreturn game:GetService("HttpService"):JSONDecode([==[' + json.dumps(data, separators=(',', ':')) + ']==])\n')
        return image
    images = {'SamaraSurfaceAtlas': write_image('SamaraSurfaceAtlas', N, N, raw)}
    for slot, name in ((1, 'SamaraBrickTile'), (7, 'SamaraRoofTile')):
        xx, yy = (slot % 4) * CELL, (slot // 4) * CELL
        pixels = b''.join(raw[(y * N + xx) * 4:(y * N + xx + CELL) * 4] for y in range(yy, yy + CELL))
        images[name] = write_image(name, CELL, CELL, pixels)
    return images


def unwrap(obj, images):
    """Independent polygon islands into explicit material trims, with a pixel gutter.

    Large walls are authored as masonry/panel modules. No projection of one facade
    photograph across the building. Mesh normals select the consistent UV plane.
    """
    mesh = obj.data
    # Do not add texture nodes to the materials shared by historical unwrapped assets.
    for index, source in enumerate(list(mesh.materials)):
        if source is None:
            continue
        slot = MAPPING.get(source.name)
        if slot is None:
            continue
        mat = source.copy()
        mat.name = source.name + '_Atlas'
        mat['atlas_slot'] = slot
        mat['texture_name'] = 'SamaraBrickTile' if slot == 1 else 'SamaraRoofTile' if slot == 7 else 'SamaraSurfaceAtlas'
        node = mat.node_tree.nodes.new('ShaderNodeTexImage')
        node.image, node.interpolation = images[mat['texture_name']], 'Linear'
        mat.node_tree.links.new(node.outputs['Color'], mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
        mesh.materials[index] = mat
    layer = mesh.uv_layers.new(name='SurfaceAtlasUV')
    for poly in mesh.polygons:
        mat = mesh.materials[poly.material_index]
        slot = mat.get('atlas_slot')
        if slot is None:
            continue
        normal = poly.normal
        major = max(range(3), key=lambda i: abs(normal[i]))
        axes = (1, 2) if major == 0 else (0, 2) if major == 1 else (0, 1)
        coords = [mesh.vertices[mesh.loops[i].vertex_index].co for i in poly.loop_indices]
        mins = [min(v[a] for v in coords) for a in axes]
        spans = [max(v[a] for v in coords) - mins[k] for k, a in enumerate(axes)]
        repeat_texture = mat['texture_name'] != 'SamaraSurfaceAtlas'
        wheel_tire = obj.name in ('CarWheel', 'MopedWheel') and slot == 10
        angles = [(math.atan2(vertex.z, vertex.y) / math.tau) % 1 for vertex in coords]
        for j, (i, vertex) in enumerate(zip(poly.loop_indices, coords)):
            if repeat_texture:
                if slot == 1:
                    u, v = vertex[axes[0]] / 3.6, vertex[axes[1]] / 1.8
                else:
                    u, v = vertex[axes[1]] / 8, vertex[axes[0]] / 8
                layer.data[i].uv = (u, v)
                continue
            if wheel_tire:
                # Cylindrical island, with an explicit seam: tread continuity must
                # survive all the small profile quads around the tire shoulder.
                u = angles[j]
                if max(angles) - min(angles) > .5 and u < .5:
                    u = 1.0
                width = .8 if obj.name == 'CarWheel' else .45
                v = max(0, min(1, (vertex.x + width / 2) / width))
            else:
                # Constant world texel density. Stretching a complete atlas cell
                # across a 0.03-stud bevel selects distant mip levels and bleeds
                # neighboring colors, producing sparkling white/red edge dots.
                extent = 8 if slot in (0, 1, 4, 5, 6, 7) else 3
                scale = max(extent, max(spans) / .9)
                u, v = [.5 + (vertex[a] - mins[k] - spans[k] / 2) / scale
                        for k, a in enumerate(axes)]
            gutter = 24
            layer.data[i].uv = ((slot % 4 + (gutter + u * (CELL - gutter * 2)) / CELL) / 4,
                                (slot // 4 + (gutter + v * (CELL - gutter * 2)) / CELL) / 4)
    obj['SurfaceAtlas'] = 'SamaraSurfaceAtlas'

