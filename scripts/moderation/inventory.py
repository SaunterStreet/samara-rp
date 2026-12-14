"""Enumerate shipment media by bytes, including FBX graph links and GLB image views."""
import base64
import hashlib
import json
import struct
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "assets/sources/_pipeline/polish"))
import visual_only as fbx

IMAGE = {".png", ".jpg", ".jpeg", ".bmp", ".tga", ".dds", ".tif", ".tiff",
         ".webp", ".svg", ".exr", ".gif", ".ktx", ".ktx2", ".basis", ".avif", ".heic"}
SCOPES = ["import_ready", "import-package", "exports", "interiors", "branding",
          "ui", "ui-v2", "textures", "first-minutes", "city-v2", "sources/decals",
          "sources/materials", "previews", "creator-store", "uploaded-mesh-templates.rbxmx"]
WORK = ROOT / "build/moderation"
MANIFEST = ROOT / "assets/moderation/review.json"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def fbx_media(path):
    tree, _, _ = fbx.parse(path.read_bytes())
    nodes = fbx.by_uid(tree)
    parents = defaultdict(list)
    for link in fbx.named(tree, b"Connections").children:
        _, child, parent, *_ = fbx.decode_props(link)
        parents[child].append(parent)
    def models(uid, seen):
        if uid not in nodes or uid in seen:
            return set()
        if nodes[uid].name == b"Model":
            return {fbx.label(nodes[uid])}
        return set().union(*(models(p, seen | {uid}) for p in parents[uid]))
    videos = defaultdict(list)
    for node in nodes.values():
        if node.name == b"Video":
            for parent in parents[fbx.decode_props(node)[0]]:
                videos[parent].append(node)
    for uid, node in nodes.items():
        if node.name not in (b"Video", b"Texture"):
            continue
        paths = [fbx.decode_props(n)[0].decode().replace("\\", "/")
                 for n in node.children if n.name.lower() in (b"relativefilename", b"filename")]
        content = fbx.named(node, b"Content")
        raw = fbx.decode_props(content)[0] if content and content.count else None
        if uid in videos:
            # Connected Texture nodes normally duplicate their Video. A different
            # filename on the Texture is a distinct possible importer input.
            linked = videos[uid]
            aliases = {fbx.decode_props(n)[0].decode().replace("\\", "/") for v in linked
                       for n in v.children if n.name.lower() in (b"relativefilename", b"filename")}
            paths = [p for p in paths if p not in aliases]
            if not paths and not raw:
                continue
        yield str(uid), paths, raw, sorted(models(uid, set()))


def glb_media(path):
    data = path.read_bytes()
    length, kind = struct.unpack_from("<I4s", data, 12)
    if data[:4] != b"glTF" or struct.unpack_from("<II", data, 4) != (2, len(data)) or kind != b"JSON":
        raise ValueError("Invalid GLB header")
    doc = json.loads(data[20:20+length])
    binary = data[28+length:]
    for i, img in enumerate(doc.get("images", [])):
        if "bufferView" in img:
            view = doc["bufferViews"][img["bufferView"]]
            assert view["buffer"] == 0
            off = view.get("byteOffset", 0)
            end = off + view["byteLength"]
            if off < 0 or end <= off or end > len(binary):
                raise ValueError("Image outside GLB buffer")
            yield str(i), [img.get("name", "image")], binary[off:end], []
        else:
            uri = img["uri"]
            if uri.startswith("data:"):
                yield str(i), ["image"], base64.b64decode(uri.split(",", 1)[1], validate=True), []
            else:
                yield str(i), [uri], None, []


def candidates(path, names):
    choices = []
    for n in names:
        if n:
            if not Path(n).is_absolute():
                choices.append(path.parent / n)
    choices.extend(path.parent / Path(n).name for n in names if n)
    choices.extend(Path(n) for n in names if Path(n).is_absolute())
    seen = set()
    for p in choices:
        p = p.resolve()
        if p in seen:
            continue
        seen.add(p)
        if (ROOT in p.parents or path.parent in p.parents) and "_rejected" not in p.parts and p.is_file():
            yield p


def resolve(path, names):
    return next(candidates(path, names), None)


def scan(roots, cache=None):
    entries, issues, containers = [], [], []
    def add(loc, data, file, parts=(), model=""):
        sha = digest(data)
        if cache and not file:
            p = cache / sha
            if not p.exists():
                p.write_bytes(data)
            file = p
        entries.append(dict(path=loc, sha=sha, file=str(file.relative_to(ROOT)) if file and ROOT in file.parents else str(file or ""), parts=parts, model=model))
    for root in roots:
        for p in sorted(root.rglob("*") if root.is_dir() else [root]):
            ext = p.suffix.lower()
            if ext not in IMAGE | {".fbx", ".glb"} or not p.is_file():
                continue
            loc = str(p.relative_to(ROOT)) if ROOT in p.parents else str(p)
            if ext in IMAGE:
                add(loc, p.read_bytes(), p)
                continue
            containers.append(loc)
            try:
                for uid, names, raw, parts in (fbx_media(p) if ext == ".fbx" else glb_media(p)):
                    key = loc + "#" + uid
                    if raw:
                        add(key, raw, None, parts, p.stem)
                    else:
                        files = list(candidates(p, names))
                        if not files:
                            issues.append([key, names, parts])
                        seen = set()
                        for src in files:
                            data = src.read_bytes()
                            sha = digest(data)
                            if sha not in seen:
                                add(key, data, src, parts, p.stem)
                                seen.add(sha)
            except Exception as exc:
                issues.append([loc, [repr(exc)], []])
    return dict(entries=entries, issues=issues, containers=containers)


def roots():
    return [ROOT / "assets" / s for s in SCOPES]


if __name__ == "__main__":
    if "--inventory" in sys.argv:
        cache = WORK / "embedded"
        cache.mkdir(parents=True, exist_ok=True)
        result = scan(roots(), cache)
        (WORK / "inventory.json").write_text(json.dumps(result, ensure_ascii=False))
        print(len(result["entries"]), "uses;", len(set(r["sha"] for r in result["entries"])), "unique;", len(result["issues"]), "unresolved")
    else:
        targets = [Path(p).resolve() for p in sys.argv[1:]] or roots()
        from gate import verify
        print("Проверено файлов и ссылок:", verify(targets, bool(sys.argv[1:])))
