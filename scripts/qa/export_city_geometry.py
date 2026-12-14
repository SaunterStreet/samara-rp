"""Capture the saved city for the two geometry checks, in an already open Studio Edit.

    python3 scripts/qa/export_city_geometry.py --studio-id ID --output build/city-inspection

Writes scene.json and meshdata/<assetid>.geom using the local Studio bridge.
The place, imported assets and Terrain are read-only throughout this inspection.
"""

import argparse
import base64
import json
from pathlib import Path
import re
import struct
import sys
import time
import uuid

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
from studio_mcp import StudioMCP


def execute(client, studio_id, code):
    message = client.request(
        "tools/call",
        {
            "name": "execute_luau",
            "arguments": {
                "studio_id": studio_id,
                "datamodel_type": "Edit",
                "code": code,
            },
        },
        timeout=160,
    )
    output = "\n".join(b["text"] for b in message["content"] if b["type"] == "text")
    if message.get("isError"):
        raise RuntimeError(output)
    return output


def read_buffer(run, cache, length):
    # A chunk must fit in a Studio MCP text result after base64 encoding.
    output = bytearray()
    for offset in range(0, length, 48_000):
        chunk = min(length - offset, 48_000)
        encoded = run(
            f"local b=buffer.create({chunk}) buffer.copy(b,0,{cache}.buffer,{offset},{chunk}) "
            "return buffer.tostring(game.EncodingService:Base64Encode(b))"
        )
        decoded = base64.b64decode(encoded, validate=True)
        if len(decoded) != chunk:
            raise ValueError("Неполный блок геометрии")
        output.extend(decoded)
    return output


def complete_mesh(path):
    if not path.is_file():
        return False
    with path.open("rb") as f:
        header = f.read(8)
    if len(header) != 8:
        return False
    vertices, faces = struct.unpack("<II", header)
    return (
        vertices > 0
        and faces > 0
        and path.stat().st_size == 8 + 12 * (vertices + faces)
    )


def export(client, studio_id, out):
    deadline = time.monotonic() + 5
    while True:
        discovered = client.call("list_roblox_studios", {})
        studios = json.loads(discovered["content"][0]["text"])["studios"]
        target = next((s for s in studios if s.get("id") == studio_id), {})
        if target.get("file") and target.get("mode") or time.monotonic() >= deadline:
            break
        time.sleep(0.15)
    if (
        target.get("file") != "SamaraCity.rbxl"
        or target.get("mode") != "Edit"
        or target.get("persistedToCloud")
    ):
        raise ValueError("Выберите открытый локальный SamaraCity.rbxl в Edit")
    mesh_dir = out / "meshdata"
    mesh_dir.mkdir(parents=True, exist_ok=True)
    survey = (ROOT / "tools/studio/city_fixes/GeometryAudit.luau").read_text()
    mesh_reader = (ROOT / "scripts/qa/export_city_render_mesh.luau").read_text()
    cache = 'shared["citySceneAudit_' + uuid.uuid4().hex + '"]'

    def run(code):
        return execute(client, studio_id, code)

    try:
        state = f"assert(not game.RunService:IsRunning()) {cache}={{}} local state={cache}\n"
        setup = """
local snapshot = audit.snapshot(workspace.City, workspace.Palette)
state.buffer = buffer.fromstring(game.HttpService:JSONEncode(snapshot))
state.parts = {}
for _, part in workspace.City:GetDescendants() do
    if part:IsA("MeshPart") then
        local id = part.MeshId:match("(%d+)$")
        if id then state.parts[id] = part end
    end
end
return buffer.len(state.buffer)
"""
        length = int(
            run(
                state
                + "local audit=(function()\n"
                + survey
                + "\nend)()\n"
                + "state.read=(function()\n"
                + mesh_reader
                + "\nend)()\n"
                + setup
            )
        )
        scene = read_buffer(run, cache, length)
        data = json.loads(scene)
        ids = set()
        for row in data["buildings"]:
            for part in row["parts"]:
                match = re.search(r"(\d+)$", part[1])
                if not match:
                    raise ValueError(f"Нет числового MeshId у {row['path']}.{part[0]}")
                ids.add(match.group(1))
        (out / "scene.json").write_bytes(scene)
        for asset_id in sorted(ids):
            destination = mesh_dir / (asset_id + ".geom")
            if complete_mesh(destination):
                continue
            length = int(
                run(
                    f'local s={cache} s.buffer=s.read(assert(s.parts["{asset_id}"])) '
                    "return buffer.len(s.buffer)"
                )
            )
            raw = read_buffer(run, cache, length)
            vertices, faces = struct.unpack_from("<II", raw)
            if not vertices or not faces or length != 8 + 12 * (vertices + faces):
                raise ValueError(f"Неполная геометрия MeshId {asset_id}")
            destination.write_bytes(raw)
        print(f"{len(data['buildings'])} построек, {len(ids)} MeshId. Каталог {out}")
    finally:
        run(f"{cache}=nil return true")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--studio-id", required=True)
    cli.add_argument("--output", type=Path, required=True)
    args = cli.parse_args()
    with StudioMCP() as studio:
        export(studio, args.studio_id, args.output)
