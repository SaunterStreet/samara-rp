"""Profile one existing local StartClient on macOS; never opens Studio or saves the place.

From the repository root: python3 scripts/qa/retention_performance.py READY.json OUTPUT_DIR
READY.json contains server_id, client_id, token (StudioTestService:GetTestArgs()), uid and pid.
Move the player outdoors, unseated, and dismiss any onboarding modal before taking the series.
"""
import argparse
import base64
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import secrets
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
from studio_mcp import StudioMCP

FIXTURES = ROOT / "tests/studio"
DEVICE = "samsung_galaxy_a06"
VIEWS = json.loads((FIXTURES / "retention-views.json").read_text())
THROTTLE = re.compile(r"^(\S+?)Z,.*RenderSchedulerState.*?(Pushing|Popping) throttle render state \(count (\d+)\)")


def front_pid():
    front = subprocess.check_output(["/usr/bin/lsappinfo", "front"], text=True).strip()
    details = subprocess.check_output(["/usr/bin/lsappinfo", "info", "-only", "pid", front], text=True)
    match = re.search(r'["\s]pid["\s]*=\s*(\d+)', details)
    return int(match[1]) if match else 0


def focus(pid, force=False):
    if force or front_pid() != pid:
        subprocess.run(["/usr/bin/osascript", "-e",
                        f'tell application "System Events" to set frontmost of first application process whose unix id is {pid} to true'],
                       check=True, capture_output=True, timeout=5)


def process_log(pid):
    output = subprocess.check_output(["/usr/sbin/lsof", "-n", "-P", "-Fn", "-p", str(pid)], text=True)
    files = [Path(line[1:]) for line in output.splitlines() if line.startswith("n") and
             "/Library/Logs/Roblox/" in line and "_Studio_" in line and line.endswith(".log")]
    return next((p for p in files if p.is_file()), None)


def throttle_window(log, start, finish):
    changes = []
    if log:
        with log.open(errors="replace") as source:
            for line in source:
                match = THROTTLE.search(line)
                if match:
                    stamp = datetime.fromisoformat(match[1] + "+00:00").timestamp()
                    if stamp <= finish:
                        changes.append((stamp, int(match[3])))
    before = [state for stamp, state in changes if stamp <= start]
    within = [state for stamp, state in changes if start < stamp <= finish]
    return {"startCount": before[-1] if before else None, "changesWithin": within}


def focus_trace(pid, seconds, interval):
    end = time.monotonic() + seconds
    checks = []
    while time.monotonic() < end:
        current = front_pid()
        checks.append([time.time(), current])
        if pid != current:
            focus(pid)
        time.sleep(interval)
    checks.append([time.time(), front_pid()])
    return checks


def lua(source):
    if "]==]" in source:
        raise ValueError("Unexpected Lua delimiter")
    return "[==[" + source + "]==]"


def write(path, data):
    tmp = path.with_suffix(path.suffix + ".tmp")
    tmp.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
    tmp.replace(path)


class Session:
    def __init__(self, mcp, meta, directory):
        self.mcp, self.meta, self.directory = mcp, meta, directory
        self.pid = int(meta["pid"])
        command = subprocess.check_output(["ps", "-p", str(self.pid), "-o", "command="], text=True)
        if not all(s in command for s in ("RobloxStudio", "-task StartClient", "-studiotestservicemode", str(ROOT / "city/SamaraCity.rbxl"))):
            raise RuntimeError("The supplied PID is not a local StartClient for this place")
        self.log = process_log(self.pid)
        self.folder = "RetentionCamera" + secrets.token_hex(6)
        self.base = (f'local f=assert(game.ReplicatedStorage:FindFirstChild("{self.folder}"));'
                     'local p=game.Players:GetPlayers()[1];')
        self.rows = {"samples": [], "retries": [], "cameras": VIEWS, "pid": self.pid,
                     "device": DEVICE, "processLog": self.log.name if self.log else None,
                     "placeSHA256": hashlib.sha256((ROOT / "city/SamaraCity.rbxl").read_bytes()).hexdigest(),
                     "utc": datetime.now(timezone.utc).isoformat()}

    def execute(self, context, code, timeout=30):
        sid = self.meta[context.lower() + "_id"]
        result = self.mcp.request("tools/call", {"name": "execute_luau", "arguments": {
            "studio_id": sid, "datamodel_type": context, "code": code}}, timeout=timeout)
        raw = result["content"][0]["text"]
        if result.get("isError") or any(x in raw for x in ("MCP command:", "stack traceback", "Script execution failed")):
            raise RuntimeError(raw[:1000])
        return raw

    def server(self, code):
        return self.execute("Server", code)

    def dev(self, name):
        d = 'local d=game:GetService("StudioDeviceSimulatorService");'
        op = 'd:StopSimulationAsync();' if name == "default" else 'd:SetDeviceAsync(' + json.dumps(name) + ');'
        return self.execute("Client", d + op + "return d:GetDeviceAsync()")

    def save(self):
        write(self.directory / "performance.json", self.rows)

    def stage(self, view):
        eye, look = ["{" + ",".join(map(str, v)) + "}" for v in (view["eye"], view["lookAt"])]
        code = (self.base + 'assert(#game.Players:GetPlayers()==1);local eye=' + eye + ';local pos=Vector3.new(table.unpack(eye));'
                'p.Character.HumanoidRootPart.Anchored=true;p.Character:PivotTo(CFrame.new(pos+Vector3.yAxis));'
                'p:RequestStreamAroundAsync(pos,5);return f.Read:InvokeClient(p,"stage",eye,' + look + ')')
        assert self.server(code) == "true"
        focus(self.pid)
        time.sleep(1.2)
        res = self.server(self.base + 'return game.HttpService:JSONEncode(f.Read:InvokeClient(p,"settle"))')
        result = json.loads(res)
        if not result["stable"] or result["nearby"] == 0:
            raise RuntimeError(f'{view["view"]}: local mesh count did not settle: {result}')
        return result

    def measure(self, view, settled):
        assert self.server(self.base + 'f:SetAttribute("Data",nil);task.delay(1.5,function() '
                           'f:SetAttribute("Data",game.HttpService:JSONEncode(f.Read:InvokeClient(p,"sample"))) end);return true') == "true"
        focus(self.pid)
        checks = focus_trace(self.pid, 4.6, 0.16)
        raw = self.server(self.base + 'return f:GetAttribute("Data") or ""')
        if not raw:
            checks += focus_trace(self.pid, 4.0, 0.16)
            raw = self.server(self.base + 'return f:GetAttribute("Data") or ""')
        row = json.loads(raw)
        start, finish = row["start"], row["finish"]
        during = [pid for stamp, pid in checks if start <= stamp <= finish]
        covered = checks[0][0] <= start and checks[-1][0] >= finish
        throttle = throttle_window(self.log, start, finish)
        focused = len(during) >= 3 and all(pid == self.pid for pid in during)
        row.update(view=view["view"], streaming=settled, focusTrace=checks, focused=focused,
                   sampleWindowCovered=covered, renderThrottle=throttle)
        return row

    def capture(self, view):
        result = self.mcp.request("tools/call", {"name": "screen_capture", "arguments": {
            "studio_id": self.meta["client_id"], "capture_id": self.folder + view}}, timeout=14)
        im = next(i for i in result["content"] if i["type"] == "image")
        (self.directory / ("perf-" + view + ".jpg")).write_bytes(base64.b64decode(im["data"]))

    def run(self):
        token = json.dumps(self.meta["token"])
        uid = int(self.meta["uid"])
        state = json.loads(self.server(f'assert(game.RunService:IsStudio() and game.GameId==0 and tostring(game.StudioTestService:GetTestArgs())=={token});'
                            f'local players=game.Players:GetPlayers();local p=players[1];assert(#players==1 and p.UserId=={uid});local ch=p.Character or p.CharacterAdded:Wait();assert(ch:WaitForChild("Humanoid",12) and ch:WaitForChild("HumanoidRootPart",12) and not ch.Humanoid.SeatPart);'
                            'local a=workspace.City.Audio;local d=a:FindFirstChild("Soundscape") or a;return game.HttpService:JSONEncode('
                            '{cf={p.Character:GetPivot():GetComponents()},anchor=p.Character.HumanoidRootPart.Anchored,day=d:GetAttribute("DayClock"),hour=game.Lighting.ClockTime})'))
        self.rows["runtime"] = json.loads(self.server('local p=game.Players:GetPlayers()[1];local module=game.ServerScriptService.Server.game.DevAccess;'
                    'return game.HttpService:JSONEncode({engine=version(),gameId=game.GameId,studio=game.RunService:IsStudio(),'
                    'studioToolsEnabled=module:GetAttribute("StudioToolsEnabled"),devAllowed=p:GetAttribute("DevAllowed"),'
                    'registeredDevAction=game.ReplicatedStorage:FindFirstChild("DevAction")~=nil})'))
        old_device = self.execute("Client", f'assert(game.GameId==0 and game.RunService:IsClient() and game.Players.LocalPlayer.UserId=={uid});'
                                  'return game:GetService("StudioDeviceSimulatorService"):GetDeviceAsync()')
        folder = json.dumps(self.folder)
        src = lua((FIXTURES / "RetentionCameraSample.client.luau").read_text())
        module = lua((FIXTURES / "PerformanceProbe.luau").read_text())
        try:
            assert self.server(f'local f=Instance.new("Folder");f.Name={folder};local read=Instance.new("RemoteFunction",f);read.Name="Read";'
                               'local ready=Instance.new("RemoteEvent",f);ready.Name="Ready";local p=game.Players:GetPlayers()[1];'
                               'ready.OnServerEvent:Connect(function(plr) if p==plr then f:SetAttribute("Ready",true) end end);'
                               f'local m=Instance.new("ModuleScript",f);m.Name="PerformanceProbe";m.Source={module};f.Parent=game.ReplicatedStorage;'
                               f'local t=Instance.new("LocalScript");t.Name=f.Name;t.Source={src};t.Parent=p.PlayerGui;'
                               'local a=workspace.City.Audio;local d=a:FindFirstChild("Soundscape") or a;'
                               'd:SetAttribute("DayClock","14,2880,"..workspace:GetServerTimeNow());return true') == "true"
            for _ in range(30):
                if self.server(self.base + 'return f:GetAttribute("Ready")==true') == "true":
                    break
                time.sleep(0.3)
            else:
                raise RuntimeError("Client probe failed to initialise")
            assert self.dev(DEVICE) == DEVICE
            for view in VIEWS:
                settled = self.stage(view)
                for _ in range(4):
                    row = self.measure(view, settled)
                    render = row["renderThrottle"]
                    if row["focused"] and row["sampleWindowCovered"] and not (render["startCount"] or any(render["changesWithin"])):
                        break
                    self.rows["retries"].append(row)
                    self.save()
                    focus(self.pid, force=True)
                    time.sleep(0.6)
                else:
                    raise RuntimeError(f'{view["view"]}: no verified foreground interval')
                assert (row["quality"], row["screen"], row["touch"], row["aligned"], row["visibleAvatarParts"], row["frames"], row["players"]) == (
                    "QualityLevel1", "705, 338", True, True, 0, 90, 1), view
                assert row["SceneTrianglePeak"] >= row["medianTriangles"] > 0 and row["Frustum"]["Candidates"] <= row["Frustum"]["LoadedVisibleMeshParts"]
                self.rows["samples"].append(row)
                self.save()
                self.capture(view["view"])
                print(view["view"], round(row["fps"], 1), row["SceneTrianglePeak"], row["Frustum"]["Candidates"], round(row["ProcessMemoryMB"]), flush=True)
            self.stationary_soak()
        finally:
            cf = ",".join(map(str, state["cf"]))
            day = json.dumps(state.get("day")) if state.get("day") is not None else "nil"
            try:
                result = self.server(f'local f=game.ReplicatedStorage:FindFirstChild({folder});local p=game.Players:GetPlayers()[1];'
                                     'if f then if f:GetAttribute("Ready") then pcall(function() f.Read:InvokeClient(p,"stop") end) end;'
                                     'local t=p.PlayerGui:FindFirstChild(f.Name);if t then t:Destroy() end;f:Destroy() end;'
                                     f'local ch=p.Character;ch:PivotTo(CFrame.new({cf}));ch.HumanoidRootPart.Anchored={str(state["anchor"]).lower()};'
                                     f'local a=workspace.City.Audio;local d=a:FindFirstChild("Soundscape") or a;d:SetAttribute("DayClock",{day});'
                                     f'game.Lighting.ClockTime={state["hour"]};return true')
                self.rows["restored"] = result == "true" and self.dev(old_device) == old_device
            finally:
                self.save()

    def stationary_soak(self):
        self.rows["soakStage"] = self.stage(VIEWS[0])
        # Let the warm streaming set at the first camera settle after the eight displacements.
        focus_trace(self.pid, 30, 2.0)
        assert self.server(self.base + 'return f.Read:InvokeClient(p,"soak")') == "true"
        print("15-minute stationary warm soak started", flush=True)
        focus(self.pid)
        checks = []
        for _ in range(15):
            checks += focus_trace(self.pid, 60, 3)
            write(self.directory / "perf-soak-focus.json", checks)
        for _ in range(3):
            info = self.server(self.base + 'local r=f.Read:InvokeClient(p,"soakRows");'
                               'return game.HttpService:JSONEncode({#r,r[#r].time-r[1].time})')
            count, duration = json.loads(info)
            if duration >= 900:
                break
            checks += focus_trace(self.pid, 10, 2.0)
        assert count >= 60 and duration >= 900
        rows = []
        for index in range(1, count + 1, 5):
            chunk = self.server(self.base + 'local r=f.Read:InvokeClient(p,"soakRows");local page={};'
                                f'for i={index},math.min({index+4},#r) do table.insert(page,r[i]) end;'
                                'return game.HttpService:JSONEncode(page)')
            rows.extend(json.loads(chunk))
        assert len(rows) == count and rows[-1]["time"] - rows[0]["time"] >= 900
        assert len({(r["screen"], r["touch"], r["quality"], r["players"], r["eye"]) for r in rows}) == 1
        start, end = rows[0], rows[-1]
        write(self.directory / "perf-soak-focus.json", checks)
        write(self.directory / "perf-soak.json", {"pid": self.pid, "device": DEVICE, "view": "Station", "samples": rows,
               "duration": end["time"] - start["time"], "startMB": start["ProcessMemoryMB"], "endMB": end["ProcessMemoryMB"],
               "growthPercent": (end["ProcessMemoryMB"] / start["ProcessMemoryMB"] - 1) * 100,
               "sampledNativeThrottle": throttle_window(self.log, start["time"], end["time"])})
        print("Soak complete", len(rows), start["ProcessMemoryMB"], end["ProcessMemoryMB"], flush=True)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("ready", type=Path)
    ap.add_argument("directory", type=Path)
    options = ap.parse_args()
    options.directory.mkdir(parents=True, exist_ok=True)
    with StudioMCP() as connection:
        Session(connection, json.loads(options.ready.read_text()), options.directory).run()
