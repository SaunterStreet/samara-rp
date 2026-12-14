#!/usr/bin/env python3
"""Observe the real game's audio while another operator uses normal controls.

Example from the project root:
    python3 scripts/qa/sound_work.py --studio-id ID --job mechanic --seconds 180
The report compares counters captured in this Play. A started sound and a loaded
voice with positive PlaybackLoudness are separately reported.
"""
import argparse
import json
from pathlib import Path
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
from studio_mcp import StudioMCP


SAMPLE = '''
local p=game.Players.LocalPlayer
if not p or not p:FindFirstChild("PlayerScripts") then return "{}" end
local master=game.SoundService:FindFirstChild("Master")
local anchors=workspace:FindFirstChild("SamaraAudioEmitters")
if not master or not anchors then return "{}" end
-- Keep the first resident counter for this Play if an additional observer joins later.
local reader=p.PlayerScripts:FindFirstChild("WorkAudioAcceptanceRead") or p.PlayerScripts:FindFirstChild("SoundscapeAcceptanceRead")
if not reader then
 -- Watch actual Sound instances. A require from the command VM would create an
 -- independent mixer. Existing voices seed the baseline, not a new event.
 local api=Instance.new("BindableFunction")
 api.Name="WorkAudioAcceptanceRead"
 local watched,counts,last={},{},{}
 local peak=0
 local function played(sound)
  if not sound.SoundGroup or not sound.SoundGroup:IsDescendantOf(master) then return end
  local prior=last[sound]
  if prior and prior.key==sound.Name and os.clock()-prior.t<0.05 then return end
  last[sound]={key=sound.Name,t=os.clock()}
  counts[sound.Name]=(counts[sound.Name] or 0)+1
 end
 local function observe(item)
  if not item:IsA("Sound") or watched[item] then return end
  watched[item]=item.Played:Connect(function()played(item)end)
  if item.Playing then played(item) end
 end
 local a=anchors.DescendantAdded:Connect(observe)
 local b=game.SoundService.ChildAdded:Connect(observe)
 for _,item in anchors:GetDescendants() do observe(item) end
 for _,item in game.SoundService:GetChildren() do observe(item) end
 api.OnInvoke=function()
  local active,slots=0,0
  for sound in watched do
   if sound.Parent and sound.SoundGroup and sound.SoundGroup:IsDescendantOf(master) then
    slots+=1
    if sound.Playing then active+=1 end
   end
  end
  peak=math.max(active,peak)
  return {played=table.clone(counts),active=active,peak=peak,slots=slots}
 end
 api.Destroying:Once(function()a:Disconnect();b:Disconnect();for _,conn in watched do conn:Disconnect() end end)
 api.Parent=p.PlayerScripts
 reader=api
end
local snap=reader:Invoke("read")
local meters=p.PlayerScripts:FindFirstChild("WorkAudioMeters")
if not meters then
 local api=Instance.new("BindableFunction")
 api.Name="WorkAudioMeters"
 local metric={}
 local untilAt=0
 local dt=0
 local function capture(s)
  if not s:IsA("Sound") or not s.IsPlaying or not s.IsLoaded or s.Volume<=0 or not s.SoundGroup or not s.SoundGroup:IsDescendantOf(master) then return end
  local q=metric[s.Name]
  if not q then q={loaded=0,positive=0};metric[s.Name]=q end
  q.loaded+=1
  if s.PlaybackLoudness>0 then q.positive+=1 end
 end
 local conn=game.RunService.Heartbeat:Connect(function(delta)
  if os.clock()>untilAt then return end
  dt+=delta
  if dt<.065 then return end
  dt=0
  for _,a in anchors:GetChildren() do
   if a:IsA("BasePart") then
    local s=a:FindFirstChildOfClass("Sound")
    if s then capture(s) end
   end
  end
  for _,s in game.SoundService:GetChildren() do capture(s) end
 end)
 api.OnInvoke=function()untilAt=os.clock()+5;return metric end
 api.Destroying:Once(function()conn:Disconnect()end)
 api.Parent=p.PlayerScripts
 meters=api
end
local meter=meters:Invoke()
-- Optional render-frame sampler is installed only for short-cue acceptance.
local perFrame=p.PlayerScripts:FindFirstChild("WorkBriefCueMeter")
local shortCues=perFrame and perFrame:Invoke()
local camera=workspace.CurrentCamera
local voices={}
for _,base in {anchors,game.SoundService} do
 if base then
  for _,obj in base:GetDescendants() do
   if obj:IsA("Sound") and obj.IsPlaying and obj.SoundGroup then
    local basePart=obj.Parent
    local range=if camera and basePart and basePart:IsA("BasePart") and obj.SoundGroup.Name=="Vehicles"
        then (camera.CFrame.Position-basePart.Position).Magnitude else nil
    table.insert(voices,{key=obj.Name,loaded=obj.IsLoaded,rms=obj.PlaybackLoudness,audioAnchorRange=range,
        position=obj.TimePosition,pitch=obj.PlaybackSpeed,volume=obj.Volume})
   end
  end
 end
end
local human=p.Character and p.Character:FindFirstChildOfClass("Humanoid")
local seat=human and human.SeatPart
local vehicle=seat and seat:FindFirstAncestorWhichIsA("Model")
local ch=vehicle and vehicle:FindFirstChild("Chassis")
local head=p.Character and p.Character:FindFirstChild("Head")
local outsideRange=if ch and ch:IsA("BasePart") and camera then (ch.Position-camera.CFrame.Position).Magnitude else nil
local seatedRange=if ch and ch:IsA("BasePart") and head and head:IsA("BasePart") then (ch.Position-head.Position).Magnitude else nil
local stop=vehicle and vehicle:GetAttribute("TransitNextStopName")
local stopText
if type(stop)=="string" and stop~="" then
 local hud=p.PlayerGui:FindFirstChild("SamaraHUD")
 local canvas=hud and hud:FindFirstChild("HUDCanvas")
 local quest=canvas and canvas:FindFirstChild("CurrentQuest")
 local ride=p.PlayerGui:FindFirstChild("PassengerView")
 local label=if ride and ride.Enabled then ride:FindFirstChild("NextStop") else quest and quest:FindFirstChild("QuestTitle")
 if label and label:IsA("TextLabel") then
  local current=label
  local visible=true
  while current and current~=p.PlayerGui do
   if (current:IsA("GuiObject") and not current.Visible) or (current:IsA("ScreenGui") and not current.Enabled) then visible=false;break end
   current=current.Parent
  end
  if visible then stopText=label.Text end
 end
end
return game.HttpService:JSONEncode({t=workspace:GetServerTimeNow(),played=snap.played,
 active=snap.active,peak=snap.peak,slots=snap.slots,voices=voices,meter=meter,shortCues=shortCues,seat=seat and seat.Parent.Name,
 nextStop=stop,visibleStopText=stopText,chaseCameraRange=outsideRange,seatedListenerRange=seatedRange,
 room=p:GetAttribute("InteriorId"),touch=game:GetService("UserInputService").TouchEnabled})
'''

BRIEF_CUES = '''
local ps=game.Players.LocalPlayer.PlayerScripts
if ps:FindFirstChild("WorkBriefCueMeter") then return "ready" end
local api=Instance.new("BindableFunction")
local keys={Stamp=true,PaperSort=true,TaxiAccept=true,Impact=true,DoorClose=true,DoorWarning=true}
local rows,live,links={},{},{}
local seen={}
local anchors=assert(workspace:FindFirstChild("SamaraAudioEmitters"))
local function watch(sound)
 if not sound:IsA("Sound") or seen[sound] then return end
 seen[sound]=true
 local function started()
  local k=sound.Name
  if not keys[k] then return end
  rows[k]=rows[k] or {starts=0,frames=0,positive=0,peak=0}
  rows[k].starts+=1
  live[sound]=k
 end
 table.insert(links,sound.Played:Connect(started))
 if sound.IsPlaying then started() end
end
for _,parent in {game.SoundService,anchors} do
 for _,item in parent:GetDescendants() do watch(item) end
 table.insert(links,parent.DescendantAdded:Connect(watch))
end
table.insert(links,game.RunService.RenderStepped:Connect(function()
 for s,k in live do
  if not s.Parent or s.Name~=k or not s.IsPlaying then live[s]=nil;continue end
  if s.IsLoaded and s.Volume>0 then
   local row=rows[k]
   row.frames+=1
   local rms=s.PlaybackLoudness
   if rms>0 then row.positive+=1;row.peak=math.max(row.peak,rms) end
  end
 end
end))
api.Name="WorkBriefCueMeter"
api.Destroying:Once(function()for _,c in links do c:Disconnect() end end)
api.OnInvoke=function()return rows end
api.Parent=ps
return "ready"
'''


def unpack(result):
    text = "\n".join(b.get("text", "") for b in result["content"])
    if result.get("isError"):
        raise RuntimeError(text)
    return json.loads(text)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--studio-id", required=True)
    parser.add_argument("--job", required=True)
    parser.add_argument("--seconds", type=int, default=180)
    parser.add_argument("--brief-cues", action="store_true", help="Sample short work, vehicle door and impact sounds on each rendered frame")
    args = parser.parse_args()
    output = ROOT / "build/audio_pass/native"
    output.mkdir(parents=True, exist_ok=True)
    report = output / f"{args.job}-{int(time.time())}.ndjson"
    with StudioMCP() as mcp, report.open("x") as log:
        deadline = time.monotonic() + 20
        while time.monotonic() < deadline:
            studios = unpack(mcp.request("tools/call", {"name": "list_roblox_studios", "arguments": {}}))["studios"]
            if any(s["id"] == args.studio_id and s.get("file") == "SamaraCity.rbxl" and not s.get("persistedToCloud") for s in studios):
                break
            time.sleep(0.5)
        else:
            raise RuntimeError("The requested local original is unavailable")
        first = None
        last = {}
        loud = set()
        if args.brief_cues:
            setup = mcp.request("tools/call", {"name": "execute_luau", "arguments": {
                "code": BRIEF_CUES, "datamodel_type": "Client", "studio_id": args.studio_id,
            }})
            if setup.get("isError"):
                raise RuntimeError(setup["content"])
        deadline = time.monotonic() + args.seconds
        while time.monotonic() < deadline:
            row = unpack(mcp.request("tools/call", {"name": "execute_luau", "arguments": {
                "code": SAMPLE, "datamodel_type": "Client", "studio_id": args.studio_id,
            }}))
            if not row:
                time.sleep(0.5)
                continue
            if first is None:
                first = row["played"] or {}
            for voice in row["voices"]:
                if voice["loaded"] and voice["rms"] > 0 and voice["volume"] > 0:
                    loud.add(voice["key"])
            last = row["played"] or {}
            print(json.dumps(row, ensure_ascii=False), file=log, flush=True)
            time.sleep(0.4)
        if first is None:
            raise RuntimeError("The client's running AudioController never became available")
        change = {key: count - first.get(key, 0) for key, count in last.items() if count > first.get(key, 0)}
        print(json.dumps({"log": str(report), "starts": change, "positivePlaybackLoudness": sorted(loud)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
