"""Send one neutral line through the stock chat input in a solo, unpublished Studio test."""
import argparse
import base64
from datetime import datetime, timezone
import json
import time

from serve_sentence import ROOT, SentencePlay, native

CLIENT = """
local chat=game:GetService("TextChatService")
local player=game.Players.LocalPlayer
local input=chat.ChatInputBarConfiguration
local window=chat.ChatWindowConfiguration
local folder=chat:FindFirstChild("TextChannels")
local general=folder and folder:FindFirstChild("RBXGeneral")
local data=shared.RoadOrderChatObservation
local function xy(v) return {v.X,v.Y} end
return game.HttpService:JSONEncode({version=chat.ChatVersion.Name,defaults=chat.CreateDefaultTextChannels,
 general=general~=nil and general:IsA("TextChannel"),input=input.Enabled,window=window.Enabled,
 focused=input.IsFocused,key=input.KeyboardKeyCode.Name,target=input.TargetTextChannel and input.TargetTextChannel.Name,
 detained=player:GetAttribute("RoadDetained")==true,barAt=xy(input.AbsolutePosition),barSize=xy(input.AbsoluteSize),
 events=data and data.rows or {}})
"""
OBSERVE = """
local chat=game:GetService("TextChatService")
local general=chat.TextChannels.RBXGeneral
local player=game.Players.LocalPlayer
assert(game.GameId==0 and game.RunService:IsStudio() and #game.Players:GetPlayers()==1)
assert(player:GetAttribute("RoadDetained")==true and not shared.RoadOrderChatObservation)
local rows,connections={},{}
local function record(phase,m)
 local source=m.TextSource
 if not source or source.UserId~=player.UserId then return end
 table.insert(rows,{phase=phase,status=m.Status.Name,id=m.MessageId,channel=m.TextChannel and m.TextChannel.Name,
     text=m.Text,detained=player:GetAttribute("RoadDetained")==true})
end
table.insert(connections,chat.SendingMessage:Connect(function(m) record("sending",m) end))
table.insert(connections,general.MessageReceived:Connect(function(m) record("channel",m) end))
table.insert(connections,chat.MessageReceived:Connect(function(m) record("received",m) end))
shared.RoadOrderChatObservation={rows=rows,connections=connections}
return true
"""
CLOSE = """
local old=shared.RoadOrderChatObservation
if old then for _,connection in old.connections do connection:Disconnect() end end
shared.RoadOrderChatObservation=nil
return true
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--studio-id", required=True)
    parser.add_argument("--dev-start", action="store_true", help="Stage a detention, then release it after the test")
    args = parser.parse_args()
    output = ROOT / "build/road_order"
    output.mkdir(exist_ok=True, parents=True)
    name = "detention-chat-" + datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    evidence = {"devStart": args.dev_start, "solo": True, "passed": False}
    with native.StudioMCP() as client:
        p = SentencePlay(client, args.studio_id)

        def state():
            return p.code(CLIENT, "Client")

        def key(code):
            p.call("user_keyboard_input", datamodel_type="Client", actions=[{"action": "keyPress", "key_code": code}])

        def capture():
            reply = client.request("tools/call", {"name": "screen_capture", "arguments": {
                "studio_id": args.studio_id, "capture_id": name}})
            data = next(row["data"] for row in reply["content"] if row["type"] == "image")
            (output / (name + ".jpg")).write_bytes(base64.b64decode(data))

        started = observed = False
        try:
            initial = state()
            evidence["before"] = initial
            assert initial["version"] == "TextChatService" and initial["general"], "RBXGeneral is unavailable"
            first = p.receipt()
            if args.dev_start:
                assert not first["detained"], "Use without --dev-start for an existing sentence"
                assert p.code("local p=game.Players:GetPlayers()[1]; return not p.Character.Humanoid.SeatPart")
                assert p.code('return game.Players.LocalPlayer.PlayerGui:FindFirstChild("SentenceQAPointer")==nil', "Client")
                started = True
                p.begin()
            evidence["detention"] = p.receipt()
            s = state()
            assert s["detained"] and evidence["detention"]["seconds"] > 0 and s["input"] and s["window"], s
            p.code(OBSERVE, "Client")
            observed = True
            key(s["key"] if s["key"] != "Unknown" else "Slash")
            time.sleep(.35)
            s = state()
            if not s["focused"]:
                x, y = [round(a + b / 2) for a, b in zip(s["barAt"], s["barSize"])]
                p.call("user_mouse_input", datamodel_type="Client", actions=[
                    {"action": "moveTo", "x": x, "y": y}, {"action": "mouseButtonClick", "mouse_button": "left"}])
                time.sleep(.3)
                s = state()
            evidence["focused"] = s
            assert s["focused"] and s.get("target") in (None, "RBXGeneral"), s
            # Restrict this one local message to the canonical solo simulation.
            assert p.code("return game.GameId==0 and game.RunService:IsStudio() and #game.Players:GetPlayers()==1")
            p.call("user_keyboard_input", datamodel_type="Client", actions=[
                {"action": "textInput", "text_inputs": "Добрый день"}, {"action": "wait", "wait_time_ms": 120},
                {"action": "keyPress", "key_code": "Return"}])
            for _ in range(28):
                time.sleep(.25)
                s = state()
                delivered = [v for v in s["events"] if v["phase"] in ("channel", "received")
                             and v["channel"] == "RBXGeneral" and v["status"] == "Success"
                             and v.get("id") and v["detained"]]
                if delivered:
                    break
            evidence["after"] = s
            capture()
            assert delivered, "No successful acknowledgement from the stock RBXGeneral channel"
            evidence["passed"] = True
        except Exception as exc:
            evidence["error"] = str(exc)
            if not (output / (name + ".jpg")).exists():
                capture()
            raise
        finally:
            try:
                if observed:
                    p.code(CLOSE, "Client")
                if started and p.receipt()["detained"]:
                    if state()["focused"]:
                        key("Escape")
                        time.sleep(.2)
                    if not p.button("RoadRelease"):
                        p.click("Toggle")
                    assert p.click("RoadRelease"), "Missing DEV release button"
                    time.sleep(.8)
                    if p.button("RoadRelease"):
                        p.click("Toggle")
                    evidence["afterRelease"] = p.receipt()
                    assert not evidence["afterRelease"]["detained"], evidence["afterRelease"]
            finally:
                if started:
                    p.code('local g=game.Players.LocalPlayer.PlayerGui; local p=g:FindFirstChild("SentenceQAPointer"); '
                           'if p then p:Destroy() end; for _,b in g:GetDescendants() do '
                           'if b:IsA("GuiButton") and b:GetAttribute("SentenceQAInside") then '
                           'b:SetAttribute("SentenceQAInside",nil) end end;return true', "Client")
                p.close()
                (output / (name + ".json")).write_text(json.dumps(evidence, ensure_ascii=False, indent=2) + "\n")
                print(output / (name + ".json"))


if __name__ == "__main__":
    main()
