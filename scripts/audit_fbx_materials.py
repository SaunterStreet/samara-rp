"""Audit delivered FBX materials without opening Studio or importing geometry.

blender -b --python-exit-code 1 --python scripts/audit_fbx_materials.py -- [ROOT] [ASSET ...]
"""
import argparse
from collections import Counter, defaultdict
import json
from pathlib import Path, PurePosixPath
import re
import struct
import sys

from io_scene_fbx import parse_fbx

DEFAULT_ROOT = Path(__file__).resolve().parents[1] / "assets/sources"
MATERIALS = {"SmoothPlastic", "Glass", "Neon", "Metal", "Fabric", "Concrete", "Brick"}


def active_fbx_files(root):
    def in_catalog(path):
        return not {"_downloads", "_rejected"}.intersection(path.relative_to(root).parts)

    files = {
        path for path in root.rglob("*.fbx") if in_catalog(path)
        and not re.search(r"_v\d+\.fbx$", path.name, re.IGNORECASE)
        and not path.name.startswith(".")
    }
    files.update(
        path.with_name(path.parent.name + ".fbx")
        for path in root.rglob("prepared.json") if in_catalog(path)
    )
    return sorted(files)


def named(element, key):
    return next((child for child in element.elems if child.id == key), None)


def label(element):
    return element.props[1].split(b"\x00\x01")[0].decode("utf-8", errors="replace")


def png_path(texture, allow_flat_textures=False):
    relative = named(texture, b"RelativeFilename")
    if relative is None:
        return None
    path = PurePosixPath(relative.props[0].decode("utf-8").replace("\\", "/"))
    flat = (allow_flat_textures and len(path.parts) == 1
            and re.fullmatch(r"[A-Za-z0-9_-]+__[^/\\]+\.png", path.name) is not None)
    if not flat and (len(path.parts) != 2 or path.parts[0] != "textures" or path.suffix.lower() != ".png"):
        return None
    return path.as_posix()


def flat_valid(spec):
    if not isinstance(spec, dict):
        return False
    color = spec.get("color")
    alpha = spec.get("transparency")
    kind = spec.get("material")
    return (
        isinstance(color, list) and len(color) == 3
        and all(type(c) is int and 0 <= c <= 255 for c in color)
        and isinstance(kind, str) and kind in MATERIALS
        and type(alpha) in (int, float) and 0 <= alpha <= 1
    )


def inspect_fbx(path, allow_flat_textures=False):
    # Use Blender's FBX reader, checking the graph before Blender can merge
    # slots or search disk for a missing texture by basename.
    root, _ = parse_fbx.parse(str(path), use_namedtuple=True)
    entries = {obj.props[0]: obj for obj in named(root, b"Objects").elems if obj.props}
    connections = defaultdict(list)
    for connection in named(root, b"Connections").elems:
        kind, child, parent, *properties = connection.props
        if child in entries:
            connections[parent].append((entries[child], kind, properties))
    objects = {}
    duplicate = set()
    for uid, element in entries.items():
        if element.id != b"Model" or element.props[2] != b"Mesh":
            continue
        name = label(element)
        if name in objects:
            duplicate.add(name)
        slots = [item for item, kind, _ in connections[uid] if item.id == b"Material" and kind == b"OO"]
        # A mesh with slot indices beyond 0 violates the invariant even if
        # only one Material object is connected to its Model.
        indexes = set()
        triangles = 0
        for geom, kind, _ in connections[uid]:
            if geom.id != b"Geometry" or kind != b"OO":
                continue
            polygon_indices = named(geom, b"PolygonVertexIndex")
            if polygon_indices is not None:
                face_size = 0
                for index in polygon_indices.props[0]:
                    face_size += 1
                    if index < 0:
                        triangles += max(0, face_size - 2)
                        face_size = 0
            for layer in geom.elems:
                if layer.id == b"LayerElementMaterial":
                    ids = named(layer, b"Materials")
                    if ids is not None:
                        indexes.update(ids.props[0])
        maps = []
        for slot in slots:
            textures = defaultdict(list)
            for tex, kind, prop in connections[slot.props[0]]:
                if kind == b"OP" and tex.id == b"Texture":
                    relative = png_path(tex, allow_flat_textures)
                    clips = [item for item, link, _ in connections[tex.props[0]]
                             if item.id == b"Video" and link == b"OO"]
                    if clips and any(png_path(clip, allow_flat_textures) != relative for clip in clips):
                        relative = None
                    textures[prop[0].decode("utf-8")].append(relative)
            maps.append({"name": label(slot), "maps": dict(textures)})
        objects[name] = {"materials": maps, "indices": sorted(indexes), "triangles": triangles}
    return objects, duplicate


def audit(path, metadata_path=None, allow_flat_textures=False):
    parts, duplicates = inspect_fbx(path, allow_flat_textures)
    metadata = metadata_path or path.parent / "roblox-materials.json"
    flat = json.loads(metadata.read_text()) if metadata.is_file() else {}
    if not isinstance(flat, dict):
        return parts, ["roblox-materials.json must be a JSON object"]
    errors = [f"{name}: duplicate mesh name" for name in sorted(duplicates)]
    if not parts:
        errors.append("no mesh objects")
    for name in sorted(flat.keys() - parts.keys()):
        errors.append(f"{name}: roblox-materials.json entry without a corresponding mesh")
    for name, part in parts.items():
        if part["triangles"] > 10000:
            errors.append(f"{name}: {part['triangles']} triangles exceeds the 10000 MeshPart budget")
        slots = part["materials"]
        if len(slots) != 1 or set(part["indices"]) - {0}:
            errors.append(f"{name}: {len(slots)} material slots (indices {part['indices']})")
            continue
        maps = slots[0]["maps"]
        base = maps.get("DiffuseColor", [])
        if not maps:
            if not flat_valid(flat.get(name)):
                errors.append(f"{name}: untextured mesh requires a valid roblox-materials.json entry")
            continue
        if name in flat:
            errors.append(f"{name}: textured mesh is also in roblox-materials.json")
        if len(base) != 1 or not base[0]:
            errors.append(f"{name}: expected exactly one relative textures/*.png DiffuseColor, got {base}")
            continue
        for channel, linked_files in maps.items():
            for relative in set(linked_files):
                if not relative:
                    errors.append(f"{name}: {channel} must use a relative textures/*.png path")
                    continue
                try:
                    with (path.parent / relative).open("rb") as handle:
                        header = handle.read(24)
                    png = (
                        len(header) == 24 and header[:8] == b"\x89PNG\r\n\x1a\n"
                        and header[12:16] == b"IHDR" and min(struct.unpack(">II", header[16:24])) > 0
                    )
                except OSError:
                    png = False
                if not png:
                    errors.append(f"{name}: missing or invalid PNG {relative} ({channel})")
    return parts, errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", nargs="?", type=Path, default=DEFAULT_ROOT)
    parser.add_argument("assets", nargs="*")
    parser.add_argument("--json", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    files = [p for p in active_fbx_files(args.root) if not args.assets or p.stem in args.assets]
    if not files or set(args.assets) - {p.stem for p in files}:
        parser.error("no matching active FBX or unknown asset name")
    summary = Counter(assets=len(files))
    results = {}
    for file in files:
        try:
            parts, errors = audit(file)
        except Exception as error:
            parts, errors = {}, [f"cannot inspect FBX: {error}"]
        relative = file.relative_to(args.root).as_posix()
        results[relative] = {"parts": parts, "errors": errors}
        summary["mesh_parts"] += len(parts)
        if errors:
            summary["failed_assets"] += 1
            summary["violations"] += len(errors)
            for message in errors:
                print(f"FAIL {relative} | {message}")
    print(
        f"FBX materials: {summary['assets'] - summary['failed_assets']}/{summary['assets']} assets passed, "
        f"{summary['mesh_parts']} mesh parts, {summary['violations']} violations",
        flush=True,
    )
    if args.json:
        args.json.write_text(json.dumps(results, indent=2) + "\n")
    if summary["failed_assets"]:
        raise RuntimeError("FBX material invariant violated")


if __name__ == "__main__":
    main()
