"""Record player-operated Samara screens in an already running, selected local Play.

Example: python3 scripts/qa/ui_screen_atlas.py --studio-id ID --device a06 --language en --phone
The device and language must already be selected. For location-bound screens walk to/open the
real service first, then pass --case passport-photo --expected TakePhoto. No game event is fired.
"""

import argparse
import base64
import json
import re
import time
from pathlib import Path
from interior_doors import Play, StudioMCP

ROOT = Path(__file__).resolve().parents[2]
VISIBLE = """
local pg = game.Players.LocalPlayer.PlayerGui
local function visible(g)
    if not g:IsA("GuiObject") or not g.Visible or g.AbsoluteSize.X <= 0 or g.AbsoluteSize.Y <= 0 then return end
    local low, high = g.AbsolutePosition, g.AbsolutePosition + g.AbsoluteSize
    local scroll = nil
    local screen = nil
    local node = g.Parent
    while node and node ~= pg do
        if node:IsA("ScreenGui") then
            if not node.Enabled then return end
            screen = node
            low = low:Max(node.AbsolutePosition)
            high = high:Min(node.AbsolutePosition + node.AbsoluteSize)
        elseif node:IsA("GuiObject") then
            if not node.Visible then return end
            if node:IsA("ScrollingFrame") and not scroll then scroll = node end
            if node.ClipsDescendants or node:IsA("ScrollingFrame") then
                low = low:Max(node.AbsolutePosition)
                high = high:Min(node.AbsolutePosition + node.AbsoluteSize)
            end
        end
        node = node.Parent
    end
    if not screen then return end
    return {low=low,high=high,scroll=scroll,screen=screen}
end
"""
MEASURE = VISIBLE + """
local results = {labels={},smallText={},smallControls={},overflow={},glyphOverlaps={}}
local glyphs, buttons={},{}
local modals={CivicUI=true,DealerUI=true,DrivingSchool=true,CityMap=true,CityTimetable=true,DailyReward=true}
local function scope(g,screen)
  if modals[screen.Name] then return screen end
  local n=g
  while n and n~=screen do
    if n.Name=="Panel" or n.Name=="ModalOverlay" or n.Name=="SchoolPanel" or n.Name=="CivicWindow" or n.Name=="QuestOverlay" then return n end
    n=n.Parent
  end
end
local function overlap(a,b)
  local low,high=a.low:Max(b.low),a.high:Min(b.high)
  local w,h=high.X-low.X,high.Y-low.Y
  if w>=4 and h>=4 and w*h>=40 then return {math.round(low.X),math.round(low.Y),math.round(w),math.round(h)} end
end
local ui = game:GetService("UserInputService")
local camera = workspace.CurrentCamera
local hud=pg:FindFirstChild("SamaraHUD"); if hud then results.safeArea={hud.AbsolutePosition.X,hud.AbsolutePosition.Y,hud.AbsoluteSize.X,hud.AbsoluteSize.Y} end
results.width, results.height, results.touch = camera.ViewportSize.X,camera.ViewportSize.Y,ui.TouchEnabled
results.language = game.Players.LocalPlayer:GetAttribute("InterfaceLocale")
results.pseudo = pg:GetAttribute("LocalizationPseudo") == true
for _,g in pg:GetDescendants() do
  local label = g:IsA("TextLabel") or g:IsA("TextButton") or g:IsA("TextBox")
  if not label and not g:IsA("GuiButton") then continue end
  local v = visible(g)
  if not v or v.screen.Name == "TouchGui" or v.screen.Name == "Chat" or v.screen.Name == "DevPanel" then continue end
  local extent = v.high - v.low
  if extent.X < 1 or extent.Y < 1 then continue end
  local s, path = g.AbsoluteSize,g:GetFullName()
  local whole = extent.X >= s.X-2 and extent.Y >= s.Y-2
  local modal=scope(g,v.screen)
  if modal and g:IsA("GuiButton") and g.Active then table.insert(buttons,{g=g,scope=modal,low=v.low,high=v.high}) end
  if g:IsA("GuiButton") and g.Active and whole and (s.X < 43.95 or s.Y < 43.95) then
    table.insert(results.smallControls,{path,s.X,s.Y})
  end
  if not label or g.TextTransparency >= .98 or g.Text == "" then continue end
  table.insert(results.labels,{path,g.Text})
  if modal then
    local b=g.TextBounds
    local offset=Vector2.new(
      if g.TextXAlignment==Enum.TextXAlignment.Left then 0 elseif g.TextXAlignment==Enum.TextXAlignment.Right then s.X-b.X else (s.X-b.X)/2,
      if g.TextYAlignment==Enum.TextYAlignment.Top then 0 elseif g.TextYAlignment==Enum.TextYAlignment.Bottom then s.Y-b.Y else (s.Y-b.Y)/2)
    local top=g.AbsolutePosition+offset
    table.insert(glyphs,{g=g,scope=modal,low=top:Max(v.low),high=(top+b):Min(v.high)})
  end
  if whole and not g.TextFits then table.insert(results.overflow,{path,g.Text,s.X,s.Y,g.TextBounds.X,g.TextBounds.Y}) end
  if g.TextScaled then continue end
  local scale, n = 1,g.Parent
  while n and n ~= pg do
    local sc=n:FindFirstChildOfClass("UIScale")
    if sc then scale *= sc.Scale end
    n=n.Parent
  end
  local px=g.TextSize*scale
  if whole and px<13.95 then table.insert(results.smallText,{path,g.Text,px}) end
end
for i,a in glyphs do
  for _,b in buttons do
    if a.scope==b.scope and a.g~=b.g and not a.g:IsDescendantOf(b.g) and not b.g:IsDescendantOf(a.g) then
      local transparentHitbox=b.g:IsA("TextButton") and b.g.Text=="" and b.g.BackgroundTransparency>=.98
      local bounds=not transparentHitbox and overlap(a,b)
      if bounds then table.insert(results.glyphOverlaps,{"control",a.g:GetFullName(),a.g.Text,b.g:GetFullName(),bounds}) end
    end
  end
  for j=i+1,#glyphs do
    local b=glyphs[j]
    if a.scope==b.scope and not a.g:IsDescendantOf(b.g) and not b.g:IsDescendantOf(a.g) then
      local bounds=overlap(a,b)
      if bounds then table.insert(results.glyphOverlaps,{"text",a.g:GetFullName(),a.g.Text,b.g:GetFullName(),b.g.Text,bounds}) end
    end
  end
end
return game.HttpService:JSONEncode(results)
"""
RECT = VISIBLE + """
local fallback
for _,g in pg:GetDescendants() do
  if g:IsA("GuiButton") and (g.Name==NAME or (g:IsA("TextButton") and g.Text==NAME)) then
    local v=visible(g)
    if v then
        local middle=g.AbsolutePosition+g.AbsoluteSize/2
        local scroll=v.scroll
        local hit=v.high.X-v.low.X>5 and v.high.Y-v.low.Y>5
        local pt=(v.low+v.high)/2
        local clickable=false
        if hit then
            for _,obj in pg:GetGuiObjectsAtPosition(math.floor(pt.X), math.floor(pt.Y)) do
                if obj==g or obj:IsDescendantOf(g) then clickable=true;break end
                if obj.Active then break end
            end
        end
        local anchor=scroll and scroll.AbsolutePosition+scroll.AbsoluteSize/2
        local full = v.high-v.low
        local row=game.HttpService:JSONEncode({x=pt.X,y=pt.Y,shown=clickable,
            full=full.X>=g.AbsoluteSize.X-1 and full.Y>=g.AbsoluteSize.Y-1,
            canvasY=scroll and scroll.CanvasPosition.Y or nil,
            scroll=anchor and {anchor.X,anchor.Y} or nil,dir=anchor and (middle.Y<anchor.Y and 1 or -1) or nil})
        if clickable then return row end
        if not fallback or scroll then fallback=row end
    end
  end
end
return fallback or "null"
"""

PHONE = {
    "AudioSettings": "AudioSettings",
    "Documents": "Documents",
    "Wallet": "Wallet",
    "MyTransport": "MyTransport",
    "Fines": "Fines",
    "Daily": "Daily",
    "PhoneJobs": "PhoneJobs",
    "PhoneTaxi": "PhoneTaxi",
    "PhoneTransit": "PhoneTransit",
    "TripThanks": "TripThanks",
    "CityMap": "CityMap",
    "PhoneQuests": "PhoneQuests",
}


class Atlas:
    def __init__(self, play, directory, tag, device, language):
        self.p, self.directory, self.tag = play, directory, tag
        self.device, self.language = device, language
        self.touch = self.read(
            'return game.UserInputService.TouchEnabled and "true" or "false"'
        )
        self.offset = (0, 0)

    def calibrate(self):
        if self.touch:
            # Native MCP reports coordinates against the simulator surround, while Roblox uses the viewport.
            self.p.lua(
                """
local pg=game.Players.LocalPlayer.PlayerGui
pg:SetAttribute("AtlasProbe",nil)
local c;c=game.UserInputService.InputBegan:Connect(function(i)
 if i.UserInputType==Enum.UserInputType.Touch then pg:SetAttribute("AtlasProbe",i.Position);c:Disconnect() end
end)
return "ok"
""",
                "Client",
            )
            self.p.click(138, 97)
            time.sleep(0.18)
            observed = self.read(
                'local a=game.Players.LocalPlayer.PlayerGui:GetAttribute("AtlasProbe");return a and game.HttpService:JSONEncode({a.X,a.Y}) or "null"'
            )
            if not observed:
                raise RuntimeError("Device did not report the native probe touch")
            self.offset = (138 - observed[0], 97 - observed[1])

    def read(self, code):
        return json.loads(self.p.lua(code, "Client"))

    def rect(self, name):
        return self.read(RECT.replace("==NAME", "==" + json.dumps(name, ensure_ascii=False)))

    def tap(self, name):
        self.reveal(name, activate=True)

    def reveal(self, name, activate=False, require_full=False):
        for _ in range(30):
            r = self.rect(name)
            if not r:
                raise RuntimeError(f"Control absent: {name}")
            dx, dy = self.offset
            if r["shown"] and (not require_full or r["full"]):
                if activate:
                    self.p.click(r["x"] + dx, r["y"] + dy)
                    time.sleep(0.25)
                return
            if not r.get("scroll"):
                raise RuntimeError(f"Control covered: {name}")
            x, y = r["scroll"]
            x, y = round(x + dx), round(y + dy)
            if self.touch:
                direction = r["dir"]
                actions = [
                    {"action": "moveTo", "x": x, "y": y - 18 * direction},
                    {"action": "mouseButtonDown", "mouse_button": "left"},
                ]
                for i in range(1, 9):
                    actions += [
                        {"action": "moveTo", "x": x, "y": y + direction * (i * 5 - 18)},
                        {"action": "wait", "wait_time_ms": 30},
                    ]
                actions += [
                    {"action": "wait", "wait_time_ms": 180},
                    {"action": "mouseButtonUp", "mouse_button": "left"},
                ]
            else:
                actions = [
                    {"action": "moveTo", "x": x, "y": y},
                    {
                        "action": "scrollUp" if r["dir"] > 0 else "scrollDown",
                        "x": x,
                        "y": y,
                    },
                ]
            self.p.call("user_mouse_input", datamodel_type="Client", actions=actions)
            time.sleep(0.52)
        raise RuntimeError(f"Control could not be scrolled into view: {name}")

    def capture(self, case, expected=None):
        if expected and not self.rect(expected):
            raise RuntimeError(f"{case} missing expected control {expected}")
        data = self.read(MEASURE)
        measured = "pseudo" if data.get("pseudo") else data.get("language")
        if measured != self.language:
            raise RuntimeError(
                f"Expected {self.language} but the visible client reports {measured}"
            )
        if not data["labels"]:
            raise RuntimeError("Empty visible screen")
        stem = self.tag + "-" + case
        blocks = self.p.call(
            "screen_capture", capture_id=re.sub("[^A-Za-z0-9]", "", stem)
        )
        block = next(b for b in blocks if b["type"] == "image")
        suffix = "png" if block.get("mimeType") == "image/png" else "jpg"
        image = self.directory / (stem + "." + suffix)
        previous = self.directory / (stem + ".json")
        if previous.exists() and image.exists():
            archive = self.directory.parent / "_archive" / "screens" / str(time.time_ns())
            archive.mkdir(parents=True, exist_ok=False)
            image.rename(archive / image.name)
            previous.rename(archive / previous.name)
        image.write_bytes(base64.b64decode(block["data"]))
        data.update(
            case=case,
            device=self.device,
            requestedLanguage=self.language,
            image=image.name,
            time=time.time(),
        )
        (self.directory / (stem + ".json")).write_text(
            json.dumps(data, ensure_ascii=False, indent=2)
        )
        print(
            stem,
            "at",
            data["width"],
            data["height"],
            "overflow",
            len(data["overflow"]),
            "glyphOverlaps",
            len(data["glyphOverlaps"]),
            "small",
            len(data["smallText"]),
            len(data["smallControls"]),
            flush=True,
        )

    def close(self):
        for _ in range(6):
            for name in (
                "ClaimReward",
                "SkipArrival",
                "CloseMap",
                "CloseCivic",
                "CloseDealer",
                "CloseSchool",
                "CloseQuest",
                "Close",
                "×",
            ):
                r = self.rect(name)
                if r and r["shown"]:
                    self.tap(name)
                    break
            else:
                return

    def timetable(self):
        self.tap("TransitDiagram")
        selection = self.read(
            """local pg=game.Players.LocalPlayer.PlayerGui
local q=pg:FindFirstChild("CityTimetable");local list=q and q:FindFirstChildWhichIsA("ScrollingFrame",true)
if not list or not pg:GetAttribute("TimetableOpen") then return "null" end
local first
for _,row in list:GetChildren() do
    if row:IsA("TextButton") and row.Active and (not first or row.LayoutOrder<first.LayoutOrder) then first=row end
end
return game.HttpService:JSONEncode(first and first.Text)"""
        )
        if not selection:
            raise RuntimeError("Timetable did not present any selectable city lines")
        self.capture("TransitDiagram")
        self.tap(selection)
        self.capture("TransitDiagramLine")
        stop = self.read(
            """local g=game.Players.LocalPlayer.PlayerGui.CityTimetable
local list=g:FindFirstChildWhichIsA("ScrollingFrame",true)
local rows={}
for _,row in list:GetChildren() do
    if row:IsA("TextButton") then table.insert(rows,row) end
end
table.sort(rows,function(a,b) return a.LayoutOrder<b.LayoutOrder end)
return game.HttpService:JSONEncode(rows[3] and rows[3].Text)"""
        )
        if not stop:
            raise RuntimeError("Selected line did not list its first two stops")
        self.reveal(stop)
        self.capture("TransitDiagramStops", stop)
        self.tap("×")

    def phone(self):
        for app, case in PHONE.items():
            self.close()
            self.tap("Phone")
            if not self.rect(app):
                raise RuntimeError(
                    "Phone app missing. Prepare a local profile with an in-game phone: "
                    + app
                )
            if app == "AudioSettings":
                self.capture("Phone", app)
            self.tap(app)
            if app != "CityMap" and self.rect("PhoneJobs") and self.rect("Wallet"):
                raise RuntimeError("Phone home stayed open after clicking " + app)
            self.capture(case)
            if app == "PhoneTransit":
                self.timetable()
            if app == "Fines":
                self.tap("OpenFineGuide")
                self.capture("FineGuide", "BackToFines")
        self.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--studio-id", required=True)
    parser.add_argument("--device", required=True)
    parser.add_argument("--language", required=True, choices=["ru", "en", "pseudo"])
    parser.add_argument("--case")
    parser.add_argument(
        "--expected", help="Required named rendered button for a single case"
    )
    parser.add_argument("--reveal", action="store_true", help="Scroll the full expected button into view before capturing")
    parser.add_argument("--phone", action="store_true")
    parser.add_argument("--out", type=Path, default=ROOT / "build/ui_v3/screens")
    args = parser.parse_args()
    if not args.case and not args.phone:
        parser.error("Select --case or --phone")
    args.out.mkdir(parents=True, exist_ok=True)
    with StudioMCP() as c:
        p = Play(c, args.studio_id, "SamaraCity.rbxl", args.out)
        atlas = Atlas(
            p, args.out, args.device + "-" + args.language, args.device, args.language
        )
        if args.case:
            if args.reveal:
                if not args.expected:
                    parser.error("--reveal requires --expected")
                atlas.calibrate()
                atlas.reveal(args.expected, require_full=True)
            atlas.capture(args.case, args.expected)
        if args.phone:
            atlas.calibrate()
            atlas.phone()


if __name__ == "__main__":
    main()
