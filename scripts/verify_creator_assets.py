#!/usr/bin/env python3
"""Check the serialized art boundary; no Store code/Tools can enter the build."""
from collections import Counter
import json
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent.parent
ALLOWED = {
    "Folder", "Model", "Part", "MeshPart", "WedgePart", "CornerWedgePart",
    "UnionOperation", "SpecialMesh", "BlockMesh", "CylinderMesh",
    "SurfaceAppearance", "Sky", "MaterialVariant", "Accessory", "Attachment",
    "Shirt", "Pants", "Vector3Value",
}
REQUIRED = {
    "VolnaClassicBody", "YantarHatchBody", "VolnaSedanBody", "TaigaSUVBody",
    "TerekCrossoverBody", "KurganVanBody", "DeliveryMopedBody", "ParkedBusBody",
    "ArrivalTrain", "DaySky", "CitizenOutfit", "CivicTerminal", "BankReception", "SamaraMVPAsphalt",
    "SamaraMVPPaving", "SamaraMVPGrass", "StreetTree14", "StreetTree16",
    "SamaraStationGranite", "CitizenAvatars", "CityKhrushchevka", "CityPanelBlock",
    "CityMerchant", "CityStalinka", "CityBuildingB", "CityBuildingE", "CityCornerShop",
}
# Only engine-generated, baked R15 rigs may contain joints/avatar metadata.
# This does not admit executable classes, imported animations, Tools, UI or remotes.
AVATAR_ONLY = {
    "Humanoid", "Animator", "AnimationConstraint", "BallSocketConstraint",
    "NoCollisionConstraint", "Weld", "WrapTarget", "WrapLayer", "FaceControls",
    "BodyColors", "NumberValue", "StringValue",
}


def main():
    tree = ET.parse(ROOT / "assets/creator-store/templates.rbxmx")
    counts = Counter()
    roots = tree.getroot().findall("Item")
    assert len(roots) == 1 and roots[0].attrib["class"] == "Folder"
    names = [item.findtext("Properties/string[@name='Name']") for item in roots[0].findall("Item")]
    assert len(names) == len(set(names)), "Duplicate art template names"
    assert REQUIRED <= set(names), f"Missing templates: {REQUIRED - set(names)}"
    avatar_root = next(item for item in roots[0].findall("Item") if item.findtext("Properties/string[@name='Name']") == "CitizenAvatars")
    avatar_items = set(avatar_root.iter("Item"))
    panel_root = next(item for item in roots[0].findall("Item") if item.findtext("Properties/string[@name='Name']") == "CityPanelBlock")
    architecture_items = set(panel_root.iter("Item"))
    reviewed_textures = set(json.loads((ROOT / "assets/creator-store/architectural-textures.json").read_text()))
    assert len(avatar_root.findall("Item")) == 9, "Exactly nine baked residents"
    for item in tree.iter("Item"):
        cls = item.attrib["class"]
        assert cls in ALLOWED or (item in avatar_items and cls in AVATAR_ONLY) or (item in architecture_items and cls in {"Decal", "Texture"}), f"Executable/unreviewed imported class: {cls}"
        counts[cls] += 1
        props = item.find("Properties")
        assert props is not None
        assert props.find("ProtectedString") is None, "Source code inside an art template"
        if cls in {"Decal", "Texture"}:
            texture = (props.findtext("Content[@name='Texture']/url") or props.findtext("Content[@name='TextureContent']/uri"))
            assert not texture or texture in reviewed_textures, "Unreviewed architectural texture"
        if cls == "Vector3Value":
            assert props.findtext("string[@name='Name']") in ({"OriginalSize", "OriginalPosition"} if item in avatar_items else {"OriginalSize"}), "Only avatar scaling metadata is allowed"
        if cls in {"Part", "MeshPart", "WedgePart", "CornerWedgePart", "UnionOperation"}:
            for name, expected in {"Anchored": "true", "Massless": "true", "CanCollide": "false", "CanTouch": "false", "CanQuery": "false"}.items():
                assert props.findtext(f"bool[@name='{name}']") == expected, f"Unsafe art part {name}"
    print(f"PASS: Creator Store templates: {len(names)}; no executable classes, Tools, packages, remotes, lights or imported UI; {sum(counts.values())} instances")


if __name__ == "__main__":
    main()
