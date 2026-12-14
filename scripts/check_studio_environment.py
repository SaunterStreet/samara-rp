#!/usr/bin/env python3
"""Read-only preflight. Configuration or binaries do not prove a live MCP connection."""

import json
from pathlib import Path
import platform
import plistlib
import shutil
import subprocess


def run(command):
    try:
        result = subprocess.run(command, capture_output=True, text=True, timeout=15)
        if result.returncode == 0:
            return result.stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        pass
    return None


def main():
    roots = (Path("/Applications"), Path.home() / "Applications")
    candidates = set()
    for root in roots:
        if root.is_dir():
            candidates.update(root.glob("*Roblox*Studio*.app"))
    spotlight = run(["mdfind", "kMDItemCFBundleIdentifier == 'com.roblox.RobloxStudio'c"])
    if spotlight:
        candidates.update(Path(line) for line in spotlight.splitlines())

    studios = []
    for app in sorted(candidates):
        info_path = app / "Contents/Info.plist"
        try:
            info = plistlib.loads(info_path.read_bytes())
        except (OSError, plistlib.InvalidFileException):
            continue
        if (info.get("CFBundleIdentifier") or "").lower() != "com.roblox.robloxstudio":
            continue
        executable_name = info.get("CFBundleExecutable")
        executable = app / "Contents/MacOS" / executable_name if executable_name else None
        mcp = app / "Contents/MacOS/StudioMCP"
        studios.append({
            "app": str(app),
            "version": info.get("CFBundleShortVersionString"),
            "executable_exists": executable.is_file() if executable else False,
            "binary_architecture": run(["file", "-b", str(executable)]) if executable else None,
            "official_mcp_path": str(mcp),
            "official_mcp_binary_exists": mcp.is_file(),
        })

    codex = shutil.which("codex")
    registrations = []
    registration_status = "unavailable"
    if codex:
        raw = run([codex, "mcp", "list", "--json"])
        if raw is not None:
            try:
                data = json.loads(raw)
                rows = data if isinstance(data, list) else data.get("servers", [])
                for server in rows:
                    if not isinstance(server, dict):
                        continue
                    transport = server.get("transport") or {}
                    command = transport.get("command") or ""
                    name = server.get("name") or ""
                    if "studiomcp" in command.lower() or "roblox" in name.lower():
                        # Never print environment values, credentials or unrelated servers.
                        registrations.append({
                            "name": name,
                            "enabled": server.get("enabled"),
                            "transport": transport.get("type"),
                            "command": command,
                        })
                registration_status = "metadata_read"
            except (ValueError, AttributeError, TypeError):
                registration_status = "metadata_unreadable"

    print(json.dumps({
        "system": platform.system(),
        "macos_version": platform.mac_ver()[0],
        "architecture": platform.machine(),
        "studios": studios,
        "codex_version": run([codex, "--version"]) if codex else None,
        "registration_status": registration_status,
        "roblox_mcp_registrations": registrations,
        "acceptance_status": "NOT_VERIFIED: this preflight does not call Studio MCP or run bootstrap",
    }, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
