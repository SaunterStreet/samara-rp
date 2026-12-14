"""Observe a complete detention in an open local Studio Play, using its normal server clock.

Example: python3 tools/studio/roads_order/serve_sentence.py --studio-id ID --dev-start
Without --dev-start the player must already be serving a sentence. The local
receipt records the initial remaining time and actual final release coordinates.
"""
import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import sys
import time

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/studio/city_v3"))
import play_transit as native


class SentencePlay(native.Session):
    def __init__(self, client, studio):
        self.client, self.id = client, studio
        studios = native.parse(client.request("tools/call", {
            "name": "list_roblox_studios", "arguments": {}
        }))["studios"]
        if not any(s.get("id") == studio and s.get("file") == "SamaraCity.rbxl"
                   and s.get("mode") == "Play" and not s.get("persistedToCloud") for s in studios):
            raise ValueError("Expected local SamaraCity.rbxl Play")
        source = """
assert(game.RunService:IsStudio() and game.GameId==0 and #game.Players:GetPlayers()==1)
local folder=Instance.new("Folder")
folder.Name="RoadSentenceObservation_"..game.HttpService:GenerateGUID(false)
local read=Instance.new("BindableFunction",folder);read.Name="Read"
local obs=Instance.new("Script")
obs.Source=[=[
local api=script.Parent.Read
local service=require(game.ServerScriptService.Server.game.GameService)
api.OnInvoke=function()
 local p=assert(game.Players:GetPlayers()[1])
 local s=service.state(p);assert(s.StorageMode=="StudioMemory" and s.Ready)
 local start=s.RoadOrder
 local position=p.Character:GetPivot().Position
 local out=workspace.City.Roads.OrderEquipment.DetentionSite.ReleasePoint.Position
 return {user=p.UserId,seconds=start.Remaining,debt=start.Debt,detained=p:GetAttribute("RoadDetained")==true,
  root={position.X,position.Y,position.Z},distanceToExit=(out-position).Magnitude}
end
api:SetAttribute("Ready",true)
]=]
obs.Parent=folder;folder.Parent=game.ServerScriptService
for _=1,75 do if read:GetAttribute("Ready") then return folder.Name end task.wait(.05) end
error("The temporary Play observer failed to start")
"""
        self.observer = self.code(source)
        if not isinstance(self.observer, str) or not self.observer.startswith("RoadSentenceObservation_"):
            raise RuntimeError(self.observer)

    def receipt(self):
        return self.code("return game.HttpService:JSONEncode(game.ServerScriptService["
                         + json.dumps(self.observer) + "].Read:Invoke())")

    def close(self):
        self.code("local f=game.ServerScriptService:FindFirstChild(" + json.dumps(self.observer)
                  + ");if f then f:Destroy() end;return 'observer removed'")

    def click(self, name):
        # A scroll can keep moving after its input is delivered. Confirm which
        # actual button received MouseEnter before sending a physical click.
        for attempt in range(35):
            button = self.button(name)
            if not button:
                return False
            relative = button.get("rel", .5)
            if not .04 < relative < .96:
                x, y = round(button["sx"]), round(button["sy"])
                self.call("user_mouse_input", datamodel_type="Client", actions=[
                    {"action": "moveTo", "x": x, "y": y},
                    {"action": "scrollDown" if relative >= .96 else "scrollUp", "x": x, "y": y}])
                time.sleep(.25)
                continue
            monitor = ("local g=game.Players.LocalPlayer.PlayerGui;local n=" + json.dumps(name)
                       + ";for _,b in g:GetDescendants() do if b:IsA('GuiButton') and b.Name==n "
                       "and b:GetAttribute('SentenceQAInside') then return true end end;return false")
            for offset in (0, self.inset, -self.inset, 36, -36):
                x, y = round(button["x"]), round(button["y"] + offset)
                self.call("user_mouse_input", datamodel_type="Client", actions=[
                    {"action": "moveTo", "x": x, "y": y}])
                if self.code(monitor, "Client") is True:
                    self.call("user_mouse_input", datamodel_type="Client", actions=[
                        {"action": "moveTo", "x": x, "y": y},
                        {"action": "mouseButtonClick", "mouse_button": "left"}])
                    return True
            time.sleep(.2)
        raise RuntimeError("The pointer could not reach " + name)

    def begin(self):
        self.inset = self.code("""
local g=game.Players.LocalPlayer.PlayerGui
local watcher=Instance.new('LocalScript')
watcher.Source=[=[
local gui=script.Parent
local function watch(b)
 if not b:IsA('GuiButton') then return end
 b.MouseEnter:Connect(function() b:SetAttribute('SentenceQAInside',true) end)
 b.MouseLeave:Connect(function() b:SetAttribute('SentenceQAInside',nil) end)
end
gui.DescendantAdded:Connect(watch)
for _,b in gui:GetDescendants() do watch(b) end
script:SetAttribute('Ready',true)
]=]
watcher.Name='SentenceQAPointer';watcher.Parent=g
for _=1,50 do if watcher:GetAttribute('Ready') then return game.GuiService:GetGuiInset().Y end;task.wait(.05) end
error('Local mouse observer failed to start')
""", "Client")
        for name in ("SkipArrival", "ClaimReward", "CloseCivic", "CloseDealer", "Close"):
            if self.button(name):
                self.click(name)
                time.sleep(.45)
        if not self.button("RoadLevel4") and not self.click("Toggle"):
            raise RuntimeError("The developer panel is unavailable")
        if not self.click("RoadLevel4"):
            raise RuntimeError("Missing DEV detention preset")
        time.sleep(.75)
        if self.button("RoadLevel4"):
            self.click("Toggle")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--studio-id", required=True)
    parser.add_argument("--dev-start", action="store_true")
    args = parser.parse_args()
    folder = ROOT / "build/road_order"
    folder.mkdir(parents=True, exist_ok=True)
    output = folder / ("detention-duration-" + datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ") + ".ndjson")
    with native.StudioMCP() as client, output.open("x") as receipt:
        sim = SentencePlay(client, args.studio_id)
        try:
            if args.dev_start:
                sim.begin()
            start = time.monotonic()
            initial = sim.receipt()
            if initial["seconds"] <= 0 or not initial["detained"]:
                raise RuntimeError("The player has no active sentence")
            last_motion = start
            while True:
                elapsed = time.monotonic() - start
                current = sim.receipt()
                if current["user"] != initial["user"]:
                    raise RuntimeError("Player identity changed during observation")
                print(json.dumps(dict(elapsed=round(elapsed, 2), **current)), file=receipt, flush=True)
                if current["seconds"] == 0 and not current["detained"] and current["distanceToExit"] < 12:
                    print(f"Automatically released; initial {initial['seconds']} s; elapsed {elapsed:.1f} s; {output}")
                    break
                if elapsed > initial["seconds"] + 150:
                    raise TimeoutError(f"Automatic release unconfirmed; receipts {output}")
                if time.monotonic() - last_motion > 180:
                    # An ordinary jump keeps the actual local player active.
                    sim.keys(["Space"], .12)
                    last_motion = time.monotonic()
                time.sleep(min(14, max(1, current["seconds"] / 4)))
        finally:
            sim.close()


if __name__ == "__main__":
    main()
