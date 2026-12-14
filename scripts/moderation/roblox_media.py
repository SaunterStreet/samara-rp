"""Read serialized Roblox texture properties, including current Content aliases."""
import json
import re
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

from inventory import ROOT

BASE = set("TextureID TextureId Texture TexturePack EmissiveMask ColorMap NormalMap RoughnessMap MetalnessMap Image HoverImage PressedImage ShirtTemplate PantsTemplate Graphic SkyboxBk SkyboxDn SkyboxFt SkyboxLf SkyboxRt SkyboxUp SkyboxBack SkyboxDown SkyboxFront SkyboxLeft SkyboxRight SunTexture MoonTexture CursorIcon MouseIcon".split())
PROPERTIES = BASE | {s + "Content" for s in BASE}
URI = re.compile(r"(?:rbxassetid://|https?://(?:www\.roblox\.com|assetdelivery\.roblox\.com)/+[^?#]*\?(?:[^#]*&)?id=)(\d+)", re.I)


def key(uri):
    match = URI.fullmatch(uri)
    return match[1] if match else uri


def script_refs(source):
    # Literal image IDs in UI/catalog tables also activate textures at runtime.
    for match in re.finditer(r"rbxassetid://[0-9]+|https?://(?:www\.roblox\.com|assetdelivery\.roblox\.com)/+asset/\?id=[0-9]+",source):
        before = source[max(match.start()-45,0):match.start()]
        if re.search(r"""(?:["'](?:MeshId|SoundId|AnimationId)["']\s*:|\.(?:MeshId|AnimationId|SoundId)\s*=)\s*["']$""",before):
            continue
        yield match.group()


def xml_refs(path):
    refs = {}
    def visit(item, prefix):
        props = item.find("Properties")
        name = item.get("class")
        if props is not None:
            name = props.findtext("string[@name='Name']", name)
        here = prefix + "/" + name
        if props is not None:
            for p in props:
                field = p.get("name", "")
                if field == "Source" and item.get("class") in {"Script","LocalScript","ModuleScript"}:
                    for uri in script_refs(p.text or ""):
                        refs.setdefault(uri, []).append(here + "/Source")
                if field in PROPERTIES:
                    value = "".join(p.itertext()).strip()
                    if value:
                        refs.setdefault(value, []).append(here + "/" + field)
        for child in item.findall("Item"):
            visit(child, here)
    root = ET.parse(path).getroot()
    if root.tag != "roblox":
        raise ValueError("Invalid Roblox XML")
    for item in root.findall("Item"):
        visit(item, "")
    return refs


def read_refs(path):
    if path.suffix.lower() == ".rbxmx":
        return xml_refs(path)
    with tempfile.TemporaryDirectory(prefix="moderation-rojo-") as temp:
        folder = Path(temp)
        project = folder / "read.project.json"
        xml = folder / "read.rbxmx"
        project.write_text(json.dumps({"name": "Audit", "tree": {"$className": "Folder", "Asset": {"$path": str(path.resolve())}}}))
        rojo = shutil.which("rojo") or str(ROOT / ".tools/bin/rojo")
        subprocess.run([rojo, "build", str(project), "-o", str(xml)], check=True, stdout=subprocess.DEVNULL)
        return xml_refs(xml)
