"""Drive one complete scheduled shift via the keyboard and visible HUD in the
already running local main place. No edit, start, stop, publish or save calls.

python tools/studio/city_v3/play_transit.py Bus --dev-stage --studio-id <id>
Use --resume after an interruption. All samples go to build/city_v3.
"""

import argparse
import bisect
import json
import math
from pathlib import Path
import sys
import time

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "scripts"))
from studio_mcp import StudioMCP

KINDS = ("Bus", "Trolley", "Minibus")
STATE = """
local p=assert(game.Players:GetPlayers()[1])
local s=game.ServerStorage.CityV3TransitProbe:Invoke("state")
assert(s.StorageMode=="StudioMemory","Only unpublished memory profiles are eligible")
local h=p.Character and p.Character:FindFirstChildOfClass("Humanoid")
local seat=h and h.SeatPart
local root=p.Character.HumanoidRootPart
local model=seat and seat:FindFirstAncestorWhichIsA("Model")
local chassis=model and model:FindFirstChild("Chassis")
local v=chassis or root
local pose=v.CFrame
local t=s.TransportWork and s.TransportWork.Task
local parking=s.TransportVehiclePosition
local function coords(x) return if typeof(x)=="Vector3" then {x.X,x.Y,x.Z} else nil end
return game:GetService("HttpService"):JSONEncode({
 kind=s.TransportWork and s.TransportWork.Kind,job=s.Job,occupation=s.Occupation,taxi=s.Taxi and s.Taxi.Shift,
 factory=s.FactoryJob,room=p:GetAttribute("InteriorId"),level=s.Career and s.Career.Level,license=s.LicenseB,
 seated=seat~=nil and seat.Name=="DriverSeat", vehicle=model and model.Name,parking=coords(parking),
 task=t and t.Id,stop=t and t.Stop,count=t and t.Count,stage=t and t.Stage,
 progress=t and t.Progress,goal=t and coords(t.Target),balance=s.Balance,
 pose={pose.X,pose.Z,pose.LookVector.X,pose.LookVector.Z,pose.UpVector.Y},
 speed=v.AssemblyLinearVelocity.Magnitude,yaw=v.AssemblyAngularVelocity.Y,doors=model and model:GetAttribute("DoorsOpen"),
 occupied=model and model:FindFirstChild("PassengerSeat1") and model.PassengerSeat1.Occupant~=nil
})
"""


def lua_string(value):
    return json.dumps(value, ensure_ascii=False)


def parse(reply):
    text = "\n".join(b.get("text", "") for b in reply.get("content", []))
    if reply.get("isError") or text.startswith("Error") or "stack traceback" in text:
        raise RuntimeError(text)
    try:
        return json.loads(text)
    except (ValueError, TypeError):
        return text


class Session:
    def __init__(self, client, id):
        self.client, self.id = client, id
        available = []
        for _ in range(15):
            available = parse(
                client.request(
                    "tools/call", {"name": "list_roblox_studios", "arguments": {}}
                )
            ).get("studios", [])
            if any(s.get("id") == id for s in available):
                break
            time.sleep(0.4)
        assert any(
            s.get("id") == id
            and s.get("file") == "SamaraCity.rbxl"
            and s.get("mode") == "Play"
            for s in available
        ), "Main local place must already be in Play"
        self.code(
            """
assert(game.RunService:IsStudio() and game.RunService:IsRunning())
local storage=game.ServerStorage
local probe=storage:FindFirstChild("CityV3TransitProbe")
if probe and probe:GetAttribute("Ready") then return "ready" end
assert(not probe,"An unrelated or incomplete probe exists")
probe=Instance.new("BindableFunction") probe.Name="CityV3TransitProbe" probe.Parent=storage
local scriptInstance=Instance.new("Script")
scriptInstance.Name="CityV3TransitObserver"
scriptInstance.Source=[==[
local srv=game.ServerScriptService.Server
local probe=game.ServerStorage.CityV3TransitProbe
probe.OnInvoke=function(action,id)
 local p=assert(game.Players:GetPlayers()[1])
 if action=="state" then return require(srv.game.GameService).state(p) end
 if action=="receipt" then
  assert(type(id)=="string" and #id<=64)
  local profiles=require(srv.game.GameService).testProfiles()
  assert(profiles.mode=="StudioMemory")
  local data=profiles:get(p.UserId)
  return data.Operations["transport-work:"..id]==true
 end
 assert(action=="prerequisites","Unknown operation")
 local store=require(srv.game.GameService).testProfiles() assert(store.mode=="StudioMemory")
 local career=require(srv.game.CareerRules)
 local ok,why=store:apply(p.UserId,"transit-drive-prerequisites",function(data)
  data.LicenseB=true data.Civic.Passport=true data.Career.XP=math.max(data.Career.XP,career.threshold(8))
  return true,"local prerequisites"
 end) assert(ok,why)
 return "ready"
end
probe:SetAttribute("Ready",true)
]==]
scriptInstance.Parent=game.ServerScriptService
for i=1,40 do if probe:GetAttribute("Ready") then return "ready" end task.wait(.05) end
error("Temporary game-context observer failed to start")"""
        )

    def call(self, name, **args):
        return parse(
            self.client.request(
                "tools/call",
                {"name": name, "arguments": {"studio_id": self.id, **args}},
                timeout=90,
            )
        )

    def code(self, source, dm="Server"):
        result = self.call("execute_luau", datamodel_type=dm, code=source)
        if isinstance(result, str):
            try:
                return json.loads(result)
            except ValueError:
                pass
        return result

    def state(self):
        return self.code(STATE)

    def look(self):
        self.code(
            """
local p=game.Players.LocalPlayer local h=p.Character.HumanoidRootPart
local t=nil local d=22
for _,v in workspace:GetDescendants() do
 if v:IsA("ProximityPrompt") and v.Enabled and v.Parent:IsA("BasePart") then
  local dist=(v.Parent.Position-h.Position).Magnitude
  if dist<d then t,d=v.Parent,dist end
 end
end
if t then local flat=(t.Position-h.Position)*Vector3.new(1,0,1)
 local dir=if flat.Magnitude>.05 then flat.Unit else h.CFrame.LookVector
 workspace.CurrentCamera.CFrame=CFrame.lookAt(h.Position+Vector3.yAxis*2-dir*4.5,t.Position)
end return "ok" """,
            "Client",
        )

    def keys(self, keys, seconds):
        actions = [{"action": "keyDown", "key_code": k} for k in keys]
        actions.append(
            {"action": "wait", "wait_time_ms": int(min(9, max(0.045, seconds)) * 1000)}
        )
        actions.extend({"action": "keyUp", "key_code": k} for k in reversed(keys))
        self.call("user_keyboard_input", datamodel_type="Client", actions=actions)

    def drive_keys(self, requested, seconds):
        # Keep steering held through a physical turn, including the time spent
        # observing the car. Releasing between samples straightens a heavy bus.
        previous = getattr(self, "held", set())
        desired = set(requested)
        actions = [
            {"action": "keyUp", "key_code": k} for k in sorted(previous - desired)
        ]
        actions.extend(
            {"action": "keyDown", "key_code": k} for k in sorted(desired - previous)
        )
        actions.append({"action": "wait", "wait_time_ms": int(seconds * 1000)})
        self.held = desired
        self.call("user_keyboard_input", datamodel_type="Client", actions=actions)

    def walk(self, point):
        self.call(
            "character_navigation",
            datamodel_type="Client",
            x=point[0],
            y=point[1],
            z=point[2],
        )

    def button(self, name):
        return self.code(
            """
local gui=game.Players.LocalPlayer.PlayerGui
for _,b in gui:GetDescendants() do
 if not b:IsA('GuiButton') or b.Name~=NAME or not b.Active then continue end
 local p=b local on=true local xy=b.AbsolutePosition+b.AbsoluteSize*.5
 local scroll=b:FindFirstAncestorWhichIsA('ScrollingFrame')
 while p and p~=gui do
  if p:IsA('GuiObject') and not p.Visible or p:IsA('LayerCollector') and not p.Enabled then on=false break end
  p=p.Parent
 end
 if on then
  local rel=scroll and (xy.Y-scroll.AbsolutePosition.Y)/scroll.AbsoluteSize.Y
  local aim=scroll and (scroll.AbsolutePosition+scroll.AbsoluteSize*.5)
  return game.HttpService:JSONEncode({x=xy.X,y=xy.Y,rel=rel,sx=aim and aim.X,sy=aim and aim.Y})
 end
end return 'null'""".replace(
                "NAME", lua_string(name)
            ),
            "Client",
        )

    def click(self, name):
        for _ in range(32):
            rect = self.button(name)
            if not rect:
                return False
            visible = "rel" not in rect or 0.04 < rect["rel"] < 0.96
            x, y = [round(rect[k]) for k in (("x", "y") if visible else ("sx", "sy"))]
            act = (
                "mouseButtonClick"
                if visible
                else ("scrollDown" if rect["rel"] >= 0.96 else "scrollUp")
            )
            click = {"action": act, "x": x, "y": y}
            if visible:
                click["mouse_button"] = "left"
            self.call(
                "user_mouse_input",
                datamodel_type="Client",
                actions=[{"action": "moveTo", "x": x, "y": y}, click],
            )
            if visible:
                return True
            time.sleep(0.12)
        return False


class Road:
    def __init__(self, points):
        self.seg = []
        self.ends = []
        self.length = 0
        for a, b in zip(points, points[1:]):
            d = math.dist(a, b)
            if d < 0.01:
                continue
            u = ((b[0] - a[0]) / d, (b[1] - a[1]) / d)
            self.seg.append((a, u, d))
            self.length += d
            self.ends.append(self.length)
        assert (
            len(self.seg) >= 2 and math.dist(points[0], points[-1]) < 2
        ), "Expected a closed scheduled route"

    def project(self, point, hint=None, heading=None):
        candidates = []
        for i, (a, u, d) in enumerate(self.seg):
            x, z = point[0] - a[0], point[1] - a[1]
            s = min(d, max(0, x * u[0] + z * u[1]))
            offset = self.ends[i] - d + s
            distance = math.hypot(x - u[0] * s, z - u[1] * s)
            if hint is not None:
                offset += round((hint - offset) / self.length) * self.length
                if abs(offset - hint) > 125:
                    continue
            facing = (
                0
                if heading is None
                else 1 - max(-1, min(1, u[0] * heading[0] + u[1] * heading[1]))
            )
            candidates.append((distance + 2 * facing, offset, distance))
        if not candidates:
            raise ValueError("No local road section to project on")
        _, progress, distance = min(candidates)
        return progress, distance

    def at(self, progress):
        progress %= self.length
        i = min(len(self.seg) - 1, bisect.bisect_right(self.ends, progress))
        a, u, d = self.seg[i]
        local = progress - self.ends[i] + d
        return a[0] + u[0] * local, a[1] + u[1] * local

    def goal(self, p, progress):
        offset, _ = self.project(p)
        offset += math.floor((progress - offset) / self.length) * self.length
        if offset < progress - 18:
            offset += self.length
        return offset


def read_route(session, kind):
    points = session.code(
        """
local a={}
for _,v in workspace.City.Markers.Waypoint:GetChildren() do
 if v:GetAttribute("Route")==KIND then a[v:GetAttribute("Order")]={v.Position.X,v.Position.Z} end
end return game.HttpService:JSONEncode(a)""".replace(
            "KIND", lua_string(kind)
        )
    )
    return Road(points)


def hire(session, kind, dev_stage):
    if dev_stage:
        for modal in ("SkipArrival", "CloseCivic", "ClaimReward"):
            if session.click(modal):
                time.sleep(0.45)
    start = session.state()
    if (
        start.get("kind")
        or start.get("factory")
        or start.get("occupation")
        or start.get("job")
        or start.get("taxi")
    ):
        raise RuntimeError(
            "Finish the previous job through the HUD before starting a transit test"
        )
    if start.get("room"):
        raise RuntimeError(
            "Exit the current interior through the door before staging a shift"
        )
    if dev_stage:
        # Prerequisites only, before approaching the desk. No route movement or payment is prepared.
        session.code(
            'return game.ServerStorage.CityV3TransitProbe:Invoke("prerequisites")'
        )
    approach = session.code(
        """
local p=game.Players:GetPlayers()[1] local h=p.Character.HumanoidRootPart local marker
for _,m in workspace.City.Markers.Desk:GetChildren() do if m:GetAttribute('Id')==KIND then marker=m end end
assert(marker,'Missing transport desk') local dir=marker.CFrame.LookVector*Vector3.new(1,0,1)
dir=if dir.Magnitude>.1 then dir.Unit else Vector3.zAxis
local at=marker.Position+dir*3.4
if DEV then
 p:RequestStreamAroundAsync(marker.Position,5)
 local pos=marker.Position+dir*12+Vector3.yAxis*2.5
 p.Character:PivotTo(CFrame.lookAt(pos,pos-dir)*h.CFrame:ToObjectSpace(p.Character:GetPivot()))
end return game.HttpService:JSONEncode({at.X,at.Y,at.Z})""".replace(
            "KIND", lua_string(kind)
        ).replace(
            "DEV", str(dev_stage).lower()
        )
    )
    time.sleep(0.55)
    session.walk(approach)
    for _ in range(10):
        if session.click("TransportHire" + kind) or session.click("Hire" + kind):
            break
        if dev_stage and any(
            session.click(name) for name in ("SkipArrival", "CloseCivic", "ClaimReward")
        ):
            time.sleep(0.5)
            continue
        session.look()
        session.keys(["E"], 0.18)
        time.sleep(0.5)
    else:
        raise RuntimeError("No visible hire button at the desk")
    time.sleep(0.65)
    s = session.state()
    if s.get("kind") != kind:
        raise RuntimeError(("Assignment was not accepted by the server", s))
    session.click("Close")
    target = session.code(
        """
local p=game.Players:GetPlayers()[1] local m=assert(workspace.Vehicles:FindFirstChild(KIND.."_"..p.UserId),"No dispatched vehicle")
local seat=assert(m:FindFirstChild("DriverSeat",true))
local v=seat.Position+seat.CFrame.RightVector*3.5
return game.HttpService:JSONEncode({v.X,v.Y,v.Z})""".replace(
            "KIND", lua_string(kind)
        )
    )
    session.walk(target)
    session.look()
    session.keys(["F"], 0.18)
    time.sleep(0.45)
    if not session.state()["seated"]:
        raise RuntimeError(
            "Walk to the driver's prompt and enter with F; then --resume"
        )
    return start["balance"]


def turn(fx, fz, dx, dz):
    return math.atan2(fx * dz - fz * dx, fx * dx + fz * dz)


def drive(session, kind, initial_balance, log, deadline):
    route = read_route(session, kind)
    first = session.state()
    if first.get("kind") != kind or not first["seated"]:
        raise RuntimeError(
            "A seated player with the matching active contract is required"
        )
    task = first["task"]
    hired_balance = initial_balance
    initial_balance = first["balance"]
    before_settlement = initial_balance
    progress = target = previous_stop = None
    observed = set()
    no_progress_since = time.monotonic()
    anchor = None
    last_control = 0
    last_recovery_at = None
    recovery_attempts = 0
    while time.monotonic() < deadline:
        s = session.state()
        now = time.monotonic()

        def save(event, **data):
            row = {
                "time": time.time(),
                "event": event,
                "kind": kind,
                "task": task,
                **data,
            }
            with log.open("a") as f:
                f.write(json.dumps(row, ensure_ascii=False) + "\n")
            if event != "keys":
                print(row, flush=True)

        if not s.get("task"):
            delta = s["balance"] - initial_balance
            paid = session.code(
                'return game.ServerStorage.CityV3TransitProbe:Invoke("receipt",'
                + lua_string(task)
                + ")"
            )
            save(
                "end",
                balance=s["balance"],
                delta=delta,
                initial_balance=initial_balance,
                before_settlement=before_settlement,
                settlement_delta=s["balance"]-before_settlement,
                pre_drive_change=initial_balance-hired_balance,
                doors=sorted(observed),
                payment_receipt=paid,
            )
            if (
                delta <= 0
                or paid is not True
                or first.get("stop", 1) == 1
                and len(observed) < first["count"]
            ):
                raise RuntimeError(
                    "No complete sequence of boarding events and confirmed fare"
                )
            return
        if s["task"] != task or not s["seated"] or s["pose"][4] < 0.55:
            raise RuntimeError(("Vehicle, task or upright pose changed", s))
        # Settling closes the active job atomically. Keep the last active balance
        # separate from the ride-wide difference and any onboarding reward.
        before_settlement = s["balance"]
        x, z, fx, fz, _ = s["pose"]
        speed = s["speed"]
        stop = s["stop"]
        stage = s["stage"]
        if stage in ("StopReady", "Board"):
            if getattr(session, "held", set()):
                session.drive_keys([], 0.05)
            # The built-in UI only offers one server-authorized action here.
            if speed > 1.15:
                session.keys(["S"], min(0.65, max(0.12, speed / 16)))
                continue
            if stage == "Board":
                if stop not in observed:
                    save(
                        "door-open",
                        stop=stop,
                        doors=s.get("doors"),
                        rider=s.get("occupied"),
                    )
                observed.add(stop)
                if (s.get("progress") or 0) < 0.998:
                    time.sleep(0.35)
                    continue
            if now - last_control > 0.8:
                if stage == "Board":
                    save(
                        "boarding-complete",
                        stop=stop,
                        rider=s.get("occupied"),
                        doors=s.get("doors"),
                    )
                if not session.click("TramDoors") and not session.click(
                    "TransportChoice1"
                ):
                    raise RuntimeError(("No visible boarding control", stage, stop))
                last_control = now
            time.sleep(0.24)
            no_progress_since = now
            continue
        if stage != "Drive":
            raise RuntimeError(("Unexpected task stage", stage))
        progress, error = route.project((x, z), progress, (fx, fz))
        if error > 36:
            raise RuntimeError(("Outside lane corridor", round(error, 1), s))
        # A newer manual city supplies real signal heads. Older scenes have no
        # such capability. Waiting on red must not trigger obstacle recovery.
        observe_signal = getattr(session, "wait_at_road_signal", None)
        if observe_signal and observe_signal(s):
            anchor = progress
            no_progress_since = time.monotonic()
            continue
        if stop != previous_stop:
            goal = s["goal"]
            target = route.goal((goal[0], goal[2]), progress)
            save(
                "leg",
                stop=stop,
                count=s["count"],
                goal=goal,
                along=round(progress, 1),
                distance=round(target - progress, 1),
                doors=s.get("doors"),
                rider=s.get("occupied"),
            )
            previous_stop = stop
            anchor = progress
            no_progress_since = now
        remaining = max(0, target - progress)
        if abs(progress - anchor) > 2:
            anchor = progress
            no_progress_since = now
        if now - no_progress_since > 5 and speed < 1.0 and remaining > 6:
            if last_recovery_at is None or abs(progress - last_recovery_at) > 32:
                recovery_attempts = 0
            if recovery_attempts >= 2:
                raise RuntimeError(
                    ("No physical progress after two reverse maneuvers", stop, s)
                )
            gx, gz = route.at(progress + 32)
            needed = turn(fx, fz, gx - x, gz - z)
            reverse = ["S", "A" if needed > 0 else "D"]
            save("reverse-clearance", stop=stop, pose=s["pose"], keys=reverse)
            session.drive_keys(reverse, 3.3)
            session.drive_keys([], 0.08)
            recovery_attempts += 1
            last_recovery_at = progress
            no_progress_since = time.monotonic()
            continue
        # Look ahead along the public path; slow down before sharp street corners
        # and the stop itself. No actuation occurs except ordinary key presses.
        ahead = min(remaining + 3, max(22, min(38, 19 + 0.55 * speed)))
        gx, gz = route.at(progress + ahead)
        angle = turn(fx, fz, gx - x, gz - z)
        tx, tz = route.at(progress + max(ahead + 9, min(60, speed * 1.6)))
        signed_bend = turn(gx - x, gz - z, tx - gx, tz - gz)
        bend = abs(signed_bend)
        yaw = s.get("yaw", 0)
        desired_rate = signed_bend * speed / max(12, math.hypot(tx - gx, tz - gz))
        steering_error = angle + 0.32 * (yaw + desired_rate)
        cruise = min(
            33, 8 + 25 * max(0, 1 - bend / 1.25), 9 + 24 * max(0, 1 - abs(angle) / 1.12)
        )
        if hasattr(route, "corner_speed"):
            cruise = min(cruise, route.corner_speed(progress, kind))
        # The 30-stud bus swings its nose toward the curb while entering a bay.
        # Ease off before the lane change, while there is room to straighten.
        if remaining < 115:
            cruise = min(cruise, 16)
        limit = min(cruise, math.sqrt(max(0, (remaining - 2) * 14)))
        keys = []
        if speed > limit + 1.4:
            keys.append("S")
        elif speed < limit + 0.3:
            keys.append("W")
        if abs(steering_error) > 0.055 and remaining > 4:
            keys.append("D" if steering_error > 0 else "A")
        # At low speed one modest throttle pulse can close the last few studs.
        if remaining <= 5 and speed > 1:
            keys = ["S"]
        elif remaining <= 5 and speed <= 1:
            keys = []
        duration = (
            max(0.16, min(1.65, 0.8 + remaining / 95))
            if abs(steering_error) < 0.055 and abs(yaw) < 0.075 and bend < 0.1
            else 0.28 if abs(angle) > 0.35 else 0.44
        )
        if remaining < 26:
            duration = min(duration, 0.33)
        save(
            "keys",
            stop=stop,
            stage=stage,
            pose=s["pose"],
            stud_s=round(speed, 2),
            along=round(progress, 1),
            remaining=round(remaining, 1),
            keys=keys,
            seconds=duration,
        )
        session.drive_keys(keys, duration if keys else min(duration, 0.22))
    raise TimeoutError("Transit test deadline elapsed")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("kind", choices=KINDS)
    parser.add_argument("--studio-id", required=True)
    phase = parser.add_mutually_exclusive_group()
    phase.add_argument("--dev-stage", action="store_true")
    phase.add_argument("--resume", action="store_true")
    parser.add_argument("--minutes", type=float, default=23)
    args = parser.parse_args()
    directory = ROOT / "build/city_v3"
    directory.mkdir(parents=True, exist_ok=True)
    with StudioMCP() as client:
        s = Session(client, args.studio_id)
        before = (
            s.state()["balance"] if args.resume else hire(s, args.kind, args.dev_stage)
        )
        log = directory / f"drive-{args.kind}-{int(time.time())}.ndjson"
        print("Physical observations:", log, flush=True)
        try:
            drive(s, args.kind, before, log, time.monotonic() + args.minutes * 60)
        finally:
            if getattr(s, "held", set()):
                s.drive_keys([], 0.05)


if __name__ == "__main__":
    main()
