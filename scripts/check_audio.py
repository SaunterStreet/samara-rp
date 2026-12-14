"""Verify the shipped audio catalog, documented licenses and the single playback boundary."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
library = ROOT / "src/shared/audio/SoundLibrary.luau"
mixer = ROOT / "src/client/audio/AudioController.luau"
source = library.read_text()
docs = (ROOT / "docs/SOUNDS.md").read_text()
groups = {"Ambient", "Vehicles", "World", "UI", "Notifications"}
entries = re.findall(r"^\s*([A-Za-z]\w*)\s*=\s*\{([^{}]*)\}", source, re.M)
rows = re.findall(r"^\| (\w+) \| \[(\d+) · ([^]]+)\]\(https://create\.roblox\.com/store/asset/(\d+)\) \| ([\d.,]+) \| (\w+) \| ([^|]+) \|", docs, re.M)
documented = {key: (asset, group) for key, asset, name, link, length, group, use in rows
              if asset == link and name.strip() and use.strip() and float(length.replace(",", ".")) > 0}
assert len(documented) == len(rows), "Duplicate or incomplete audio evidence row"
catalog = {}
for key, body in entries:
    assert key not in catalog, f"Duplicate sound key {key}"
    asset = re.search(r"\bId\s*=\s*(\d+)\b", body)
    group = re.search(r'\bGroup\s*=\s*"(\w+)"', body)
    assert asset and group and group[1] in groups, f"Missing asset/group for {key}"
    catalog[key] = (asset[1], group[1])
assert catalog and catalog == documented, "SoundLibrary and docs/SOUNDS.md differ in key, ID or group"

# Numeric IDs in image, mesh and animation assets belong to other libraries.
# Reject every use of a catalog audio ID outside this library, as well as
# alternate sound loaders (including a previously unknown hardcoded SoundId).
ids = re.compile(r"(?<!\d)(?:" + "|".join({value[0] for value in catalog.values()}) + r")(?!\d)")
loaders = re.compile(r'''(?:\bSoundId\b|\bAudioContent\b|rbxasset://sounds/|Instance\.new\s*\(\s*["'](?:Sound|AudioPlayer)["'])''')
for path in (ROOT / "src").rglob("*.luau"):
    if path == library or "meshes" in path.parts or "textures" in path.parts:
        continue
    code = path.read_text()
    assert not ids.search(code), f"{path.relative_to(ROOT)} contains a catalog ID"
    if path != mixer:
        assert not loaders.search(code), f"Bypassed SoundLibrary in {path.relative_to(ROOT)}"
    else:
        assert not re.search(r"rbxassetid://\d", code), "Mixer must obtain IDs from SoundLibrary"
    for key in re.findall(r'\b(?:Audio|Feedback)\.play\(\s*"([A-Za-z]\w*)"', code):
        if key not in {"Click", "Success"}:
            assert key in catalog, f"Unknown audio cue {key} in {path.relative_to(ROOT)}"
print(f"PASS audio: {len(catalog)} keys, {len(set(v[0] for v in catalog.values()))} licensed Creator Store IDs, documented playback boundary")
