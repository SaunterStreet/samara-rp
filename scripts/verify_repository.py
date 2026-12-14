#!/usr/bin/env python3
"""Offline checks for documentation links and the actual Rojo build boundary."""

import json
from pathlib import Path
import re
import subprocess
from urllib.parse import unquote, urlsplit
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parent.parent
REQUIRED_DOCS = (
    "PROJECT_VISION.md",
    "MARKET_RESEARCH.md",
    "TECHNICAL_RESEARCH.md",
    "ARCHITECTURE.md",
    "GAME_DESIGN.md",
    "ROADMAP.md",
    "RISKS.md",
    "DECISIONS.md",
    "GOAL_3_REPORT.md",
    "GOAL_4_REPORT.md",
    "GOAL_5_REPORT.md",
    "GOAL_5_1_REPORT.md",
)


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def child_item(parent, name):
    matches = [
        item for item in parent.findall("Item")
        if item.findtext("Properties/string[@name='Name']") == name
    ]
    require(len(matches) == 1, f"Expected one built instance named {name}")
    return matches[0]


def verify_text_chat(project, built):
    """Protected chat settings must ship in the Place, not only live Studio."""
    declared = project["tree"].get("TextChatService", {})
    require(declared.get("$ignoreUnknownInstances") is True, "Preserve Roblox-created chat children")
    settings = {
        "TextChatService": {
            "ChatVersion": ("TextChatService", "token", "1"),
            "CreateDefaultCommands": (True, "bool", "true"),
            "CreateDefaultTextChannels": (True, "bool", "true"),
        },
        "ChatWindowConfiguration": {
            "Enabled": (True, "bool", "true"),
            "HorizontalAlignment": ("Left", "token", "1"),
            "VerticalAlignment": ("Top", "token", "1"),
            "WidthScale": (0.75, "float", "0.75"),
            "HeightScale": (0.75, "float", "0.75"),
        },
        "ChatInputBarConfiguration": {"Enabled": (True, "bool", "true")},
    }
    chat = child_item(built, "TextChatService")
    for class_name, properties in settings.items():
        node = declared if class_name == "TextChatService" else declared.get(class_name, {})
        require(node.get("$className") == class_name, f"Missing project chat class: {class_name}")
        item = chat if class_name == "TextChatService" else child_item(chat, class_name)
        require(item.attrib["class"] == class_name, f"Wrong built chat class: {class_name}")
        require(
            len(built.findall(f".//Item[@class='{class_name}']")) == 1,
            f"Expected one built chat singleton: {class_name}",
        )
        for name, (source_value, xml_type, xml_value) in properties.items():
            label = f"{class_name}.{name}"
            require(node.get("$properties", {}).get(name) == source_value, f"Wrong project chat setting: {label}")
            require(
                item.findtext(f"Properties/{xml_type}[@name='{name}']") == xml_value,
                f"Wrong built chat setting: {label}; rebuild and reopen the Place",
            )


def main():
    # A successful build with a different executable version is not reproducible.
    manifest = (ROOT / "rokit.toml").read_text(encoding="utf-8")
    for tool in ("rojo", "stylua", "selene"):
        pin = re.search(rf'^{tool}\s*=\s*"[^"@]+@([^"]+)"', manifest, re.MULTILINE)
        require(pin is not None, f"Missing exact version pin for {tool}")
        version_output = subprocess.check_output([tool, "--version"], text=True)
        actual = re.search(r"\d+\.\d+\.\d+", version_output)
        require(actual is not None, f"Cannot read {tool} version: {version_output}")
        require(actual.group() == pin.group(1), f"Wrong {tool} version; expected {pin.group(1)}")

    for name in REQUIRED_DOCS:
        require((ROOT / "docs" / name).is_file(), f"Missing document: {name}")

    markdown = [ROOT / "README.md", ROOT / "AGENTS.md"]
    markdown += list((ROOT / "docs").glob("*.md"))
    markdown += [ROOT / "tests/README.md", ROOT / "assets/README.md"]
    link_count = 0
    archived_link_count = 0
    cleanup = ROOT / "docs/CLEANUP_2026-11.md"
    removed = []
    if cleanup.exists():
        manifest = re.search(r"<!-- cleanup-removed-paths: (\[.*?\]) -->", cleanup.read_text(), re.DOTALL)
        if manifest:
            removed = [(ROOT / name).resolve() for name in json.loads(manifest.group(1))]
    for path in markdown:
        require(path.is_file(), f"Missing file: {path.relative_to(ROOT)}")
        content = path.read_text(encoding="utf-8")
        require(content.strip(), f"Empty document: {path.relative_to(ROOT)}")
        # These project documents use inline links, without spaces in targets.
        for target in re.findall(r"\[[^\]\n]+\]\(([^\s)]+)\)", content):
            parsed = urlsplit(target)
            if parsed.scheme or not parsed.path:
                continue
            require(not parsed.path.startswith("/"), f"Non-portable link: {target}")
            destination = (path.parent / unquote(parsed.path)).resolve()
            require(destination.is_relative_to(ROOT), f"Link outside repository: {target}")
            if not destination.exists():
                legacy_report = path.parent == ROOT / "docs" and re.match(r"GOAL_[1-8](?:_|\.)", path.name)
                archived = any(destination == item or destination.is_relative_to(item) for item in removed)
                if legacy_report and archived:
                    archived_link_count += 1
                    continue  # Owner-approved historical links, individually documented before cleanup.
                require(False, f"Broken link in {path.name}: {target}")
            link_count += 1

    project = json.loads((ROOT / "default.project.json").read_text())
    require(project["tree"]["$className"] == "DataModel", "Expected DataModel project")
    built = ET.parse(ROOT / "build/roblox-rp.rbxlx").getroot()
    verify_text_chat(project, built)
    localization_declared = project["tree"].get("LocalizationService", {})
    require(localization_declared.get("$className") == "LocalizationService", "Missing native localization service")
    localization_service = child_item(built, "LocalizationService")
    localization_table = child_item(localization_service, "GameText")
    require(localization_table.attrib["class"] == "LocalizationTable", "GameText must be a native LocalizationTable")
    require(localization_table.findtext("Properties/string[@name='SourceLocaleId']") == "ru-ru", "Russian must remain the source locale")
    server = child_item(child_item(built, "ServerScriptService"), "Server")
    client = child_item(
        child_item(child_item(built, "StarterPlayer"), "StarterPlayerScripts"), "Client"
    )
    shared = child_item(child_item(built, "ReplicatedStorage"), "Shared")
    require(server.attrib["class"] == "Script", "Server must build as a Script")
    require(client.attrib["class"] == "LocalScript", "Client must build as a LocalScript")
    require(shared.attrib["class"] == "Folder", "Shared must build as a Folder")
    for bootstrap in (server, client):
        require(bootstrap.findtext("Properties/bool[@name='Disabled']") != "true", "Disabled bootstrap in build")
        require(bootstrap.findtext("Properties/bool[@name='Enabled']") != "false", "Disabled bootstrap in build")
    # Every current source must ship in its declared boundary, including the new game modules.
    for source_root, built_root, bootstrap in (
        ("server", server, "init.server.luau"),
        ("client", client, "init.client.luau"),
        ("shared", shared, None),
    ):
        for source in sorted((ROOT / "src" / source_root).rglob("*.luau")):
            relative = source.relative_to(ROOT / "src" / source_root)
            if source_root == "server" and (relative.parts[:2] in (("world", "meshes"), ("world", "textures")) or relative.as_posix() == "world/EditableMeshFallback.luau"):
                continue  # Offline archive: intentionally absent from production Rojo.
            item = built_root
            if relative.as_posix() != bootstrap:
                exit_lifecycle = source_root == "server" and relative.as_posix() == "vehicle/VehicleExitSettlement.server.luau"
                if exit_lifecycle:
                    names = (*relative.parts[:-1], "VehicleExitSettlement")
                else:
                    names = relative.parts[:-1] if source.name == "init.luau" else (*relative.parts[:-1], source.stem)
                for name in names:
                    item = child_item(item, name)
                require(item.attrib["class"] == ("Script" if exit_lifecycle else "ModuleScript"), f"Wrong class for {source}")
            built_source = item.findtext("Properties/*[@name='Source']")
            require(built_source == source.read_text(encoding="utf-8"), f"Stale built source: {source}")
            require(built_source.startswith("--!strict\n"), f"Missing strict mode: {source}")
    world = child_item(server, "world")
    built_world_names = {i.findtext("Properties/string[@name='Name']") for i in world.findall("Item")}
    require(not {"meshes", "textures", "EditableMeshFallback"} & built_world_names, "Editable payload leaked into production build")
    interiors = child_item(child_item(built, "ServerStorage"), "Interiors")
    from interiors.verify_quarter import EXPECTED, verify as verify_quarter
    verify_quarter(interiors, verbose=False, detention=True)
    expected = set(EXPECTED)
    require({item.findtext("Properties/string[@name='Name']") for item in interiors.findall("Item[@class='Model']")} == expected | {"Detention"}, "Missing private interior templates")
    for name in expected:
        template = child_item(interiors, name)
        for marker in ("Origin", "SpawnIn", "Exit"):
            require(child_item(template, marker).get("class") == "Part", f"Missing template anchor {name}/{marker}")
    require(all(i.findtext("Properties/string[@name='Name']") != "Interiors" for i in child_item(built, "Workspace").findall("Item")), "Interior templates must be staged by the server")
    native = child_item(child_item(built, "ServerStorage"), "UploadedMeshTemplates")
    ids = json.loads((ROOT / "assets/asset-ids.json").read_text())
    expected_parts = {p["Name"] for a in ids["Assets"].values() for p in a["Parts"]}
    native_parts = native.findall(".//Item[@class='MeshPart']")
    actual_parts = {p.findtext("Properties/string[@name='Name']") for p in native_parts}
    require(actual_parts == expected_parts, "Uploaded MeshPart template set is stale")
    replicated = child_item(built, "ReplicatedStorage")
    replicated_names = {i.findtext("Properties/string[@name='Name']") for i in replicated.findall(".//Item")}
    require(not ({"GameConfig", "ProfileStore", "ProfileSchema", "DataStoreAdapter", "MemoryAdapter", "GameService", "Progression", "Moped", "VehicleExitPolicy", "VehicleExitSettlement"} & replicated_names), "Private game modules leaked")
    leaked = child_item(built, "ReplicatedStorage").findall(".//Item[@class='Script']")
    require(not leaked, "Server Script leaked into ReplicatedStorage")
    workspace = child_item(built, "Workspace")
    require(
        workspace.findtext("Properties/bool[@name='StreamingEnabled']") == "true",
        "StreamingEnabled must be enabled in the built place",
    )
    require(workspace.findtext("Properties/int[@name='StreamingMinRadius']") == "128", "Streaming min radius must be 128")
    require(workspace.findtext("Properties/int[@name='StreamingTargetRadius']") == "720", "Streaming target radius must be 720 (draw distance)")
    # Enum.StreamOutBehavior.Opportunistic serializes as 2, not LowMemory (1).
    require(workspace.findtext("Properties/token[@name='StreamOutBehavior']") == "2", "Opportunistic stream-out must be enabled")
    sourcemap = json.loads((ROOT / "build/sourcemap.json").read_text())
    require(sourcemap["className"] == "DataModel", "Invalid Rojo sourcemap")
    print(f"PASS: {len(REQUIRED_DOCS)} required docs, {link_count} local links, {archived_link_count} documented legacy links, Rojo build boundaries, modern chat serialization")


if __name__ == "__main__":
    main()
