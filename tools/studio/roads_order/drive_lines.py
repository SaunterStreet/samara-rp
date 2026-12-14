"""Run an actual player shift in one already open local Studio Play.

From the project root:
 python3 build/road_order/drive_lines.py Tram1 --studio-id ID --dev-stage
 python3 build/road_order/drive_lines.py Bus3 --studio-id ID --resume
DEV prepares the licence, level and a pedestrian approach. No DEV capability
moves a vehicle, works a stop, pays wages, controls a traffic signal or boards a cab.
"""
import argparse
import base64
import json
import math
from pathlib import Path
import sys
import time

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/studio/city_v3"))
import play_transit as native

PLAN = json.loads((ROOT / "tools/studio/roads_order/transit-network.json").read_text())


class OpenRoad(native.Road):
    """The new published working ends at its destination instead of wrapping around."""
    def __init__(self, points):
        self.seg, self.ends, self.length = [], [], 0.
        for a,b in zip(points,points[1:]):
            d=math.dist(a,b)
            assert d>.01
            self.seg.append((a,((b[0]-a[0])/d,(b[1]-a[1])/d),d))
            self.length+=d
            self.ends.append(self.length)
    def at(self, progress):
        return super().at(max(0,min(progress,self.length-.001)))
    def goal(self, p, progress):
        return self.project(p)[0]

    def corner_speed(self, progress, kind):
        # Read the forward public route as a driver would. Brake on the approach.
        # The heavy steering lock is 32 degrees / (1 + speed / 45).
        wheelbase=8 if kind=="Minibus" else 20
        limit=33.0
        for ahead in (0,8,16,24,32,44,58,74):
            mid=progress+ahead
            a,b,c=[self.at(mid+i) for i in (-7,0,7)]
            lengths=math.dist(a,b)*math.dist(b,c)*math.dist(c,a)
            area=abs((b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]))
            if area<.01 or lengths<.01:
                continue
            radius=lengths/(2*area)
            steering=math.degrees(math.atan(wheelbase/radius))
            if steering<1:
                continue
            corner=max(4.8,min(33,(32/steering-1)*45*.82))
            limit=min(limit,math.sqrt(corner**2+12*max(0,ahead-4)))
        return limit


class Session(native.Session):
    def __init__(self, client, studio, line, dev):
        self.line, self.dev = line, dev
        signals=json.loads((ROOT/"tools/studio/roads_order/order.json").read_text())
        self.road_signals=[row for row in signals["lines"] if row["mode"]=="Road"]
        self.waiting_signal=None
        self.mobile_pedals=None
        self.approaching_signal=False
        deadline=time.monotonic()+30
        while True:
            rows=native.parse(client.request("tools/call",{"name":"list_roblox_studios","arguments":{}})).get("studios",[])
            place=next((r for r in rows if r.get("id")==studio),{})
            if place.get("mode")=="Play" and place.get("file")=="SamaraCity.rbxl":break
            if time.monotonic()>=deadline:raise RuntimeError(("Missing local Play",place))
            time.sleep(.2)
        super().__init__(client, studio)
        self.touch_offset=(0,0)
        viewport=self.code("""
if not game.UserInputService.TouchEnabled then return "null" end
local gui=game.Players.LocalPlayer.PlayerGui
gui:SetAttribute("TransitInputSample",nil)
local connection
connection=game.UserInputService.InputBegan:Connect(function(i)
 if i.UserInputType~=Enum.UserInputType.Touch and i.UserInputType~=Enum.UserInputType.MouseButton1 then return end
 connection:Disconnect()
 gui:SetAttribute("TransitInputSample",Vector2.new(i.Position.X,i.Position.Y))
end)
local v=workspace.CurrentCamera.ViewportSize
return game.HttpService:JSONEncode({v.X,v.Y})
""","Client")
        if viewport:
            # Studio's device bezel may shift MCP coordinates (A06: 47 px).
            x,y=round(viewport[0]*.5),6
            self.call("user_mouse_input",datamodel_type="Client",actions=[
                {"action":"moveTo","x":x,"y":y},
                {"action":"mouseButtonClick","mouse_button":"left","x":x,"y":y}])
            actual=self.code("""
local p=game.Players.LocalPlayer.PlayerGui:GetAttribute("TransitInputSample")
return p and game.HttpService:JSONEncode({p.X,p.Y}) or "null"
""","Client")
            if actual:
                self.touch_offset=(x-actual[0],y-actual[1])
                print("Device pointer offset",self.touch_offset,flush=True)

    def button(self, name):
        rect=super().button(name)
        if rect:
            for key in ("x","sx"):
                if key in rect:rect[key]+=self.touch_offset[0]
            for key in ("y","sy"):
                if key in rect:rect[key]+=self.touch_offset[1]
        return rect

    def click(self, name):
        kind = PLAN["lines"][self.line]["kind"]
        if name in ("TramDoors","TransportChoice1"):
            self.dismiss_cover()
        if name in ("TransportHire" + kind, "Hire" + kind):
            name = "Hire_" + self.line
        return super().click(name)

    def drive_keys(self, requested, seconds):
        if self.approaching_signal and requested:
            seconds=min(seconds,.35)
        if self.mobile_pedals is None:
            return super().drive_keys(requested,seconds)
        before=getattr(self,"held",set())
        after=set(requested)
        now=next((k for k in ("W","S") if k in after),None)
        keyboard=[]
        for action, changed in (("keyUp",before-after),("keyDown",after-before)):
            keyboard.extend({"action":action,"key_code":k} for k in sorted(changed-{"W","S"}))
        if keyboard:
            self.call("user_keyboard_input",datamodel_type="Client",actions=keyboard)
        mouse=[]
        if now:
            mouse.extend([{"action":"moveTo",**self.mobile_pedals[now]},
                          {"action":"mouseButtonDown","mouse_button":"left",**self.mobile_pedals[now]}])
        self.held=after
        mouse.append({"action":"wait","wait_time_ms":int(seconds*1000)})
        if now:
            # Device emulation can end a touch between separate mouse/keyboard commands.
            # Each pedal stroke is one complete native gesture.
            mouse.append({"action":"mouseButtonUp","mouse_button":"left",**self.mobile_pedals[now]})
        self.call("user_mouse_input",datamodel_type="Client",actions=mouse)

    def keys(self, keys, seconds):
        if self.mobile_pedals is not None and keys in (["W"],["S"]):
            self.drive_keys(keys,seconds)
            return self.drive_keys([],.05)
        return super().keys(keys,seconds)

    def mobile_road_controls(self,log):
        config=self.code("""
local g=workspace.CurrentCamera.ViewportSize
return game.HttpService:JSONEncode({touch=game.UserInputService.TouchEnabled,w=g.X,h=g.Y})
""","Client")
        if not config.get("touch"):
            print("Desktop road input: W/S, A/D",config,flush=True)
            return
        rects={}
        for key,name in (("W","PrototypeAccelerate"),("S","PrototypeBrake"),
                         ("A","PrototypeLeft"),("D","PrototypeRight")):
            button=self.button(name)
            assert button, ("Phone driving control unavailable",name,config)
            rects[key]={axis:round(button[axis]) for axis in ("x","y")}
        self.mobile_pedals=rects
        entry=self.state()
        # A resumed vehicle could be in a junction or already boarding.
        # Only the original stationary departure is a safe pedal test.
        if entry.get("stop")!=1 or entry.get("stage")!="Drive" or entry["speed"]>1:
            print("Resumed mobile controls",config,rects,flush=True)
            return
        self.code("""
local probe=game.ServerStorage.CityV3TransitProbe
local seat=assert(game.Players:GetPlayers()[1].Character.Humanoid.SeatPart)
local model=seat:FindFirstAncestorWhichIsA("Model")
probe:SetAttribute("LeftAngle",0);probe:SetAttribute("RightAngle",0)
local event=model:GetAttributeChangedSignal("ServiceSteeringDegrees"):Connect(function()
 local angle=model:GetAttribute("ServiceSteeringDegrees")
 probe:SetAttribute("LeftAngle",math.min(probe:GetAttribute("LeftAngle"),angle))
 probe:SetAttribute("RightAngle",math.max(probe:GetAttribute("RightAngle"),angle))
end)
task.delay(15,function() event:Disconnect() end)
return true
""")
        for direction in ("A","D"):
            point=rects[direction]
            self.call("user_mouse_input",datamodel_type="Client",actions=[
                {"action":"moveTo",**point},{"action":"mouseButtonDown","mouse_button":"left",**point},
                {"action":"wait","wait_time_ms":640},{"action":"mouseButtonUp","mouse_button":"left",**point},
                {"action":"wait","wait_time_ms":410}])
        angles=self.code("""
local s=game.ServerStorage.CityV3TransitProbe
return game.HttpService:JSONEncode({s:GetAttribute("LeftAngle"),s:GetAttribute("RightAngle")})
""")
        self.keys(["W"],1.20)
        powered=self.state()
        self.keys(["S"],min(.65,max(.2,powered["speed"]/17)))
        braked=self.state()
        row={"event":"mobile-controls","task":entry["task"],"viewport":config,"buttons":rects,
             "entrySpeed":entry["speed"],"poweredSpeed":powered["speed"],"brakedSpeed":braked["speed"],
             "pedalInput":"mouse on rendered pedal buttons","touchSteeringDegrees":angles,
             "steeringInput":"mouse on rendered direction buttons while stationary; keyboard A/D on route"}
        with log.open("a") as out:out.write(json.dumps(row,ensure_ascii=False)+"\n")
        self.screenshot(log.with_suffix(".jpg"))
        assert powered["speed"]>entry["speed"]+1 and braked["speed"]<powered["speed"]-.5, ("Pedal test failed",row)
        assert angles[0]<-4 and angles[1]>4, ("Touch steering did not turn both ways",row)
        print(row,flush=True)

    def wait_at_road_signal(self, state):
        """Read the physical approach and visible aspect; use the real service brake."""
        x,z,fx,fz,_=state["pose"]
        speed=state["speed"]
        half=10 if state["kind"]=="Minibus" else 15
        near=[]
        self.approaching_signal=False
        for signal in self.road_signals:
            ux,uz=signal["u"]
            if fx*ux+fz*uz<.72:
                continue
            dx,dz=signal["at"][0]-x,signal["at"][1]-z
            ahead=dx*ux+dz*uz
            # Keep the same approach in sight while stopped. A brake-dependent
            # look-ahead alone used to make a red signal disappear at zero speed.
            threshold = half + 6 + speed*speed/26 + speed*2.1
            if 0 <= ahead <= 80 + speed*1.9 and abs(dx*uz-dz*ux)<signal["width"]/2+2:
                self.approaching_signal=True
            if signal["id"] == self.waiting_signal:
                threshold = max(threshold, 210)
            if -1<=ahead<=threshold and abs(dx*uz-dz*ux)<signal["width"]/2+2:
                near.append((ahead,signal))
        if not near:
            self.waiting_signal=None
            return False
        _,signal=min(near,key=lambda pair:pair[0])
        group=signal["group"]
        if group in ("A","B"):
            group="Vehicle"+group
        aspect=self.code("local j=workspace.City.Roads.OrderEquipment.Junctions:FindFirstChild("
            +json.dumps(signal["junction"])+");return j and j:GetAttribute("+json.dumps(group)+') or ""')
        if aspect not in ("Red","Yellow","GreenBlink"):
            self.waiting_signal=None
            return False
        if self.waiting_signal!=signal["id"]:
            print("Waiting at",signal["id"],aspect,flush=True)
        self.waiting_signal=signal["id"]
        self.drive_keys(["S"] if speed>1.1 else [],min(.7,max(.18,speed/19)) if speed>1.1 else .5)
        return True

    def dismiss_cover(self):
        # These panels cover the door controls. Reward receipts are already
        # committed by the game; the actual button only dismisses the card.
        covering = self.code("""
local gui=game.Players.LocalPlayer.PlayerGui
for _,b in gui:GetDescendants() do
 if not b:IsA("GuiButton") then continue end
 local known=(b.Name=="ClaimReward" and b:FindFirstAncestor("RewardOverlay"))
     or (b.Name=="CloseModal" and b:FindFirstAncestor("ModalOverlay"))
     or b.Name=="CloseMap"
 if not known then continue end
 local p=b;local visible=true
 while p and p~=gui do
  if p:IsA("GuiObject") and not p.Visible or p:IsA("LayerCollector") and not p.Enabled then visible=false;break end
  p=p.Parent
 end
 if visible then return b.Name end
end
return ""
""","Client")
        if covering:
            print("Dismissing visible panel:", covering, flush=True)
            return super().click(covering)
        return False

    def needs_door_alignment(self):
        return self.code("""
local gui=game.Players.LocalPlayer.PlayerGui
for _,v in gui:GetDescendants() do
 if v:IsA("TextLabel") and v.Visible and v.Text:find("Подайте вагон",1,true) then
  local p=v.Parent;local shown=true
  while p and p~=gui do
   if p:IsA("GuiObject") and not p.Visible or p:IsA("LayerCollector") and not p.Enabled then shown=false;break end
   p=p.Parent
  end
  if shown then return true end
 end
end
return false
""","Client")

    def resume(self):
        state=self.state()
        kind=PLAN["lines"][self.line]["kind"]
        assert state.get("kind")==kind and state.get("task"), ("No matching active contract",state)
        selected=self.code("""
local p=assert(game.Players:GetPlayers()[1])
local m=workspace.Vehicles:FindFirstChild(KIND.."_"..p.UserId)
return m and m:GetAttribute("TransitLineId") or ""
""".replace("KIND",json.dumps(kind)))
        assert selected==self.line,("Active contract belongs to another line",selected)
        self.dismiss_cover()
        if not state["seated"]:
            # This uses the same real pedestrian approach as a fresh shift.
            self.walk(None)
            self.look()
            self.keys(["F"],.18)
            time.sleep(.5)
            assert self.state()["seated"], "Driver must reach the real cab"
        return state["balance"]

    def walk(self, target):
        if self.state().get("kind"):
            # After hiring the character must genuinely walk to the vehicle.
            # The driver sits on the left: aiming through its right side puts
            # the navigator inside the chassis, where Studio returns Path Blocked.
            kind=PLAN["lines"][self.line]["kind"]
            target=self.code("""
local p=game.Players:GetPlayers()[1]
local m=assert(workspace.Vehicles:FindFirstChild(KIND.."_"..p.UserId))
local seat=assert(m:FindFirstChild("DriverSeat",true))
local v=seat.Position-seat.CFrame.RightVector*6.8
local ray=RaycastParams.new();ray.FilterDescendantsInstances={m,p.Character};ray.RespectCanCollide=true
local hit=workspace:Raycast(v+Vector3.yAxis*5,-Vector3.yAxis*24,ray)
return game.HttpService:JSONEncode({v.X,if hit then hit.Position.Y+2.7 else v.Y-2,v.Z})
""".replace("KIND",json.dumps(kind)))
        # Studio's navigator sometimes returns Path Blocked on the full walk
        # from the trolley office even though the public sidewalk is continuous.
        # Walk through nearby waypoints around the building, using real inputs.
        for _ in range(40):
            next_point=self.code("""
local p=game.Players:GetPlayers()[1]
local root=p.Character.HumanoidRootPart
local goal=Vector3.new(table.unpack(GOAL));local gap=(goal-root.Position).Magnitude
if gap<4 then return 'null' end
if gap<50 then return game.HttpService:JSONEncode({goal.X,goal.Y,goal.Z}) end
local path=game.PathfindingService:CreatePath({AgentRadius=1.6,AgentHeight=5.5,WaypointSpacing=8})
path:ComputeAsync(root.Position,goal)
if path.Status~=Enum.PathStatus.Success then return game.HttpService:JSONEncode({goal.X,goal.Y,goal.Z}) end
for _,w in path:GetWaypoints() do
 if (w.Position-root.Position).Magnitude>42 then
  return game.HttpService:JSONEncode({w.Position.X,w.Position.Y+2.5,w.Position.Z})
 end
end
return game.HttpService:JSONEncode({goal.X,goal.Y,goal.Z})
""".replace("GOAL","{"+",".join(map(str,target))+"}"))
            if next_point is None:return
            super().walk(next_point)
            if math.dist(next_point,target)<.15:return
        raise RuntimeError(("The public path to the cab could not be walked",target))

    def tram_receipts(self, task, count):
        # Query the same Script security identity as GameService; read-only evidence.
        self.code("""
local storage=game.ServerStorage
if storage:FindFirstChild("CityLineWageReader") then return "ready" end
local q=Instance.new("BindableFunction")
q.Name="CityLineWageReader"
q.Parent=storage
local action=Instance.new("Script")
action.Name="CityLineWageObserver"
action.Source=[==[
game.ServerStorage.CityLineWageReader.OnInvoke=function(taskId,count)
 local p=assert(game.Players:GetPlayers()[1])
 local store=require(game.ServerScriptService.Server.game.GameService).testProfiles()
 assert(store.mode=="StudioMemory")
 local data=store:get(p.UserId)
 local receipts={}
 for i=1,count do
  if data.Operations["tram-stop:"..taskId..":"..i] then table.insert(receipts,i) end
 end
 return receipts
end
game.ServerStorage.CityLineWageReader:SetAttribute("Ready",true)
]==]
action.Parent=game.ServerScriptService
for i=1,40 do if q:GetAttribute("Ready") then return "ready" end task.wait(.05) end
error("Receipt observer failed")""")
        return self.code('return game.HttpService:JSONEncode(game.ServerStorage.CityLineWageReader:Invoke('+json.dumps(task)+','+str(count)+'))')

    def screenshot(self, path):
        result=self.client.request("tools/call",{"name":"screen_capture","arguments":{
            "studio_id":self.id,"capture_id":"TramSwitch"+self.line}})
        content=next((block for block in result.get("content",[]) if block["type"]=="image"),None)
        if content:path.write_bytes(base64.b64decode(content["data"]))

    def rail_state(self):
        return self.code("""
local p=assert(game.Players:GetPlayers()[1]);local m=workspace.Vehicles:FindFirstChild("Tram_"..p.UserId)
if not m then return "null" end
return game.HttpService:JSONEncode({line=m:GetAttribute("TransitLineId"),progress=m:GetAttribute("RouteProgress"),error=m:GetAttribute("RouteError"),
 bell=m:GetAttribute("TramBellAt"),fault=m:GetAttribute("RouteFault")})
""")


def previous_tram_evidence(directory, line, task):
    """Only count observations from this exact live shift when the input bridge reconnects."""
    seen = set()
    balance = None
    for path in sorted(directory.glob(f"shift-{line}-*.ndjson")):
        for raw in path.read_text().splitlines():
            try:
                row = json.loads(raw)
            except json.JSONDecodeError:
                continue
            if row.get("task") != task:
                continue
            if balance is None:
                balance = row.get("initial_balance", row.get("balance"))
            if row.get("stage") == "Board" and row.get("doors") is True:
                seen.add(row["stop"])
    return seen, balance


def tram(session, before, log, deadline):
    route = PLAN["lines"][session.line]
    rail = OpenRoad(route["points"])
    stop_progress = []
    for stop in route["stops"]:
        position = PLAN["stops"][stop]["road"]
        stop_progress.append(rail.project(position)[0])
    started = session.state()
    assert started.get("seated") and started.get("count") == len(stop_progress), started
    money = started["balance"]
    seen, baseline = previous_tram_evidence(log.parent, session.line, started["task"])
    if baseline is not None:
        before = baseline
    paid = []
    last_bell = None
    last_open_attempt = None
    with log.open("a") as output:
        def write(row):
            output.write(json.dumps(row, ensure_ascii=False) + "\n")
            output.flush()
        write({"line": session.line, "task": started["task"], "initial_balance": before, "stop_count": len(stop_progress)})
        while time.monotonic() < deadline:
            state = session.state()
            if not state.get("task"):
                receipts = session.tram_receipts(started["task"],len(stop_progress))
                passed = (len(seen) == len(stop_progress) and len(receipts)>=len(stop_progress)-1
                          and len(stop_progress) in receipts and state["balance"] > before)
                write({"end": passed, "serverPaidStops":receipts, "initial_balance": before, "balance": state["balance"], "stops": sorted(seen), "payments": paid})
                assert passed, state
                return
            telemetry = session.rail_state()
            assert state.get("seated") and telemetry and telemetry.get("line") == session.line, state
            if telemetry.get("bell") and telemetry["bell"] != last_bell:
                if last_bell is None:session.screenshot(log.with_suffix(".jpg"))
                last_bell=telemetry["bell"]
            if state["balance"] != money:
                paid.append((state["stop"],state["balance"]-money));money=state["balance"]
            stage, current, speed = state["stage"],state["stop"],state["speed"]
            progress = telemetry.get("progress")
            assert progress is not None, telemetry
            gap = stop_progress[current-1] - progress
            write({"time":time.time(),"line":session.line,"task":state["task"],"stop":current,"stage":stage,"speed":speed,"remaining":gap,"balance":money,"doors":state.get("doors"),"passenger":state.get("occupied"),**telemetry})
            if stage in ("StopReady","Board"):
                platform=PLAN["stops"][route["stops"][current-1]]
                if stage=="StopReady" and "board" in platform:
                    along=sum((b-a)*u for a,b,u in zip(platform["road"],platform["board"],platform["dir"]))
                    # Line up the front passenger door with the clear platform entrance.
                    to_door=gap+along-6
                    if to_door>2 and speed*speed/18 < to_door-2:
                        session.keys(["W"],min(.45,max(.15,to_door/(12+speed)*.45)))
                        continue
                if speed>1:
                    session.keys(["S"],min(1.6,max(.18,speed/11)));continue
                if stage=="Board":
                    if state.get("doors"):seen.add(current)
                    if (state.get("progress") or 0)<.998:
                        time.sleep(.45);continue
                if stage=="StopReady" and last_open_attempt==current and session.needs_door_alignment():
                    # Follow the on-screen instruction, then retry the actual door button.
                    session.keys(["W"],.84)
                    session.keys(["S"],.75)
                    last_open_attempt=None
                    continue
                if not session.click("TramDoors"):
                    raise RuntimeError(("Missing TramDoors control",state))
                last_open_attempt=current if stage=="StopReady" else None
                time.sleep(.55 if stage=="StopReady" else .9)
            elif stage=="Drive":
                if gap < -22: raise RuntimeError(("Passed scheduled platform",state,telemetry))
                if speed*speed/18 > gap-9 or gap<8 and speed>1:
                    session.keys(["S"],min(1.55,max(.15,speed/12)))
                elif gap>15:
                    session.keys(["W"],min(3.6,max(.22,(gap-speed*speed/18-10)/(speed+8))))
                else:session.keys(["W"],.27)
            else:time.sleep(.3)
    raise TimeoutError("Scheduled tram did not finish before deadline")

def phone_profile(client, studio):
    def query(source, side):
        result=native.parse(client.request("tools/call", {"name":"execute_luau","arguments":{
            "studio_id":studio,"datamodel_type":side,"code":source}}))
        if isinstance(result,str):
            try:return json.loads(result)
            except ValueError:pass
        return result
    state=query("""
assert(game.RunService:IsStudio() and game.GameId==0)
local device=game:GetService("StudioDeviceSimulatorService")
return device:GetDeviceAsync()
""","Client")
    if state not in ("default","samsung_galaxy_a06"):
        raise RuntimeError(("An unrelated device profile is active",state))
    if state=="default":
        assert query("return game.Players:GetPlayers()[1].Character.Humanoid.SeatPart==nil","Server") is True
        query("""
local device=game:GetService("StudioDeviceSimulatorService")
device:SetDeviceAsync("samsung_galaxy_a06")
return device:GetDeviceAsync()
""","Client")
    # Rebuilding the device viewport can interrupt the tool reply even after
    # Studio has applied the setting. Confirm the actual state on the next call.
    try:
        query("local g=UserSettings().GameSettings;if g.SavedQualityLevel~=Enum.SavedQualitySetting.QualityLevel1 then g.SavedQualityLevel=Enum.SavedQualitySetting.QualityLevel1 end;return true","Client")
    except RuntimeError as error:
        print("Device change response:",error,flush=True)
    for _ in range(25):
        info=query("""
local d=game:GetService("StudioDeviceSimulatorService")
local v=workspace.CurrentCamera.ViewportSize
return game.HttpService:JSONEncode({device=d:GetDeviceAsync(),width=v.X,height=v.Y,touch=game.UserInputService.TouchEnabled,quality=UserSettings().GameSettings.SavedQualityLevel.Name})
""","Client")
        if info['device']=="samsung_galaxy_a06" and info['touch'] and info['width']<900 and info['quality']=='QualityLevel1':
            print("Confirmed native device profile",info,flush=True)
            return
        time.sleep(.2)
    raise RuntimeError(("Phone profile not active",info))



def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("line", choices=sorted(PLAN["lines"]))
    ap.add_argument("--studio-id",required=True)
    ap.add_argument("--minutes",type=float,default=35)
    ap.add_argument("--phone",action="store_true",help="Switch to the native Samsung Galaxy A06 profile before the shift")
    group=ap.add_mutually_exclusive_group();group.add_argument("--resume",action="store_true");group.add_argument("--dev-stage",action="store_true")
    group.add_argument("--recover",action="store_true",help="Resume this exact contract, or physically rehire from stop 1 if it ended")
    args=ap.parse_args()
    kind=PLAN["lines"][args.line]["kind"]
    directory=ROOT/"build/road_order";directory.mkdir(exist_ok=True,parents=True)
    log=directory/f"shift-{args.line}-{int(time.time())}.ndjson"
    with native.StudioMCP() as client:
        if args.phone:phone_profile(client,args.studio_id)
        session=Session(client,args.studio_id,args.line,args.dev_stage or args.recover)
        if args.resume or args.recover and session.state().get("task"):
            before=session.resume()
        else:
            before=native.hire(session,kind,args.dev_stage or args.recover)
        now=time.monotonic(); print("Input receipt",log,flush=True)
        try:
            if kind=="Tram":tram(session,before,log,now+args.minutes*60)
            else:
                session.mobile_road_controls(log)
                native.read_route=lambda _session,_kind:OpenRoad(PLAN["lines"][args.line]["points"])
                native.drive(session,kind,before,log,now+args.minutes*60)
        finally:
            if getattr(session,"held",set()):session.drive_keys([],0.05)


if __name__=="__main__":main()
