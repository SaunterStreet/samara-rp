#!/usr/bin/env python3
"""Small stdio client for the official bundled StudioMCP; not an MCP server.

Useful for diagnostics when an already running Codex chat has not refreshed its
native tool catalog. Every call uses the real Roblox tool and its returned schema.
"""

import argparse
import json
import os
from pathlib import Path
import selectors
import subprocess
import sys
import time


class StudioMCP:
    def __init__(self):
        executable = Path("/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP")
        if not executable.is_file():
            raise RuntimeError(f"Official Studio MCP executable not found: {executable}")
        self.process = subprocess.Popen(
            [str(executable)], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL, bufsize=0,
        )
        self.selector = selectors.DefaultSelector()
        self.selector.register(self.process.stdout, selectors.EVENT_READ)
        self.buffer = b""
        self.next_id = 0

    def __enter__(self):
        try:
            self.request("initialize", {
                "protocolVersion": "2025-06-18",
                "capabilities": {},
                "clientInfo": {"name": "codex-roblox-rp-diagnostics", "version": "0.1.0"},
            })
            self.send({"jsonrpc": "2.0", "method": "notifications/initialized"})
            return self
        except BaseException:
            self.__exit__(None, None, None)
            raise

    def send(self, message):
        self.process.stdin.write((json.dumps(message) + "\n").encode())
        self.process.stdin.flush()

    def request(self, method, params, timeout=45):
        self.next_id += 1
        request_id = self.next_id
        self.send({"jsonrpc": "2.0", "id": request_id, "method": method, "params": params})
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            while b"\n" in self.buffer:
                line, self.buffer = self.buffer.split(b"\n", 1)
                if not line.strip():
                    continue
                message = json.loads(line)
                if message.get("id") != request_id:
                    continue
                if "error" in message:
                    raise RuntimeError(json.dumps(message["error"], ensure_ascii=False))
                return message["result"]
            if not self.selector.select(timeout=min(1, max(0, deadline - time.monotonic()))):
                continue
            chunk = os.read(self.process.stdout.fileno(), 65536)
            if not chunk:
                raise RuntimeError("Official StudioMCP closed stdout")
            self.buffer += chunk
        raise TimeoutError(f"Studio MCP request timed out: {method}")

    def tools(self):
        return self.request("tools/list", {})

    def call(self, name, arguments):
        tool = next((t for t in self.tools()["tools"] if t["name"] == name), None)
        if tool is None:
            raise ValueError(f"Tool not exposed by installed Studio: {name}")
        required = tool.get("inputSchema", {}).get("required", [])
        missing = [key for key in required if key not in arguments]
        if missing:
            raise ValueError(f"Missing required arguments for {name}: {missing}")
        if "studio_id" in arguments:
            # The proxy can initialize before Studio discovery finishes. Wait on
            # this same live process; never retarget an arbitrary other instance.
            deadline = time.monotonic() + 12
            while True:
                discovery = self.request("tools/call", {
                    "name": "list_roblox_studios", "arguments": {},
                })
                studios = []
                for block in discovery.get("content", []):
                    if block.get("type") != "text":
                        continue
                    try:
                        studios.extend(json.loads(block["text"]).get("studios", []))
                    except (ValueError, AttributeError):
                        continue
                if any(studio.get("id") == arguments["studio_id"] for studio in studios):
                    break
                if time.monotonic() >= deadline:
                    raise RuntimeError("Selected Studio did not connect; check Studio MCP settings")
                time.sleep(0.25)
        result = self.request("tools/call", {"name": name, "arguments": arguments})
        if result.get("isError"):
            raise RuntimeError(json.dumps(result, ensure_ascii=False))
        return result

    def __exit__(self, *_):
        self.selector.close()
        self.process.stdin.close()
        try:
            self.process.wait(timeout=2)
        except subprocess.TimeoutExpired:
            self.process.terminate()
            try:
                self.process.wait(timeout=2)
            except subprocess.TimeoutExpired:
                self.process.kill()
                self.process.wait()
        self.process.stdout.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tool", help="Official tool name, or tools to list schemas")
    parser.add_argument("--arguments", default="{}", help="JSON object for the tool")
    args = parser.parse_args()
    try:
        arguments = json.loads(args.arguments)
        if not isinstance(arguments, dict):
            raise ValueError("Arguments must be a JSON object")
        with StudioMCP() as client:
            result = client.tools() if args.tool == "tools" else client.call(args.tool, arguments)
        print(json.dumps(result, ensure_ascii=False, indent=2))
    except (OSError, RuntimeError, ValueError, TimeoutError) as error:
        print(str(error), file=sys.stderr)
        raise SystemExit(1)


if __name__ == "__main__":
    main()
