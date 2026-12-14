"""Exercise authored interior doors with real Studio keyboard and navigation tools.

Explicitly select an already running local Play session. This tool does not open,
start, stop, save or publish a place. Character positioning outside each building
and turning the camera are test preparation. The server performs both transitions.
"""

import argparse, base64, json, sys, time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
from studio_mcp import StudioMCP
from interiors.viewpoints import CAMERAS


def studios(c):
    result = c.request("tools/call", {"name": "list_roblox_studios", "arguments": {}})
    return json.loads(result["content"][0]["text"])["studios"]


class Play:
    def __init__(self, c, studio_id, filename, out):
        self.c, self.id, self.out = c, studio_id, out
        target = None
        # During the Edit→Play handoff the protocol can briefly return only the
        # persistent tab ID and name. Keep exact-file safety once identity arrives.
        deadline = time.monotonic() + 5
        while True:
            target = next((s for s in studios(c) if s.get("id") == studio_id), None)
            if target and target.get("file") and target.get("mode"):
                break
            if time.monotonic() >= deadline:
                break
            time.sleep(.10)
        if (
            not target
            or target.get("file") != filename
            or target.get("persistedToCloud")
            or target.get("mode") != "Play"
        ):
            raise RuntimeError(
                f"Expected local Play in {filename} ({studio_id}); observed {target}"
            )

    def call(self, n, **a):
        r = self.c.request(
            "tools/call",
            {"name": n, "arguments": dict(studio_id=self.id, **a)},
            timeout=32,
        )
        if r.get("isError"):
            raise RuntimeError(str(r)[:1000])
        return r["content"]

    def lua(self, s, vm="Server"):
        out = self.call("execute_luau", code=s, datamodel_type=vm)
        text = "\n".join(x["text"] for x in out if x["type"] == "text")
        if any(
            w in text
            for w in (
                "MCP command:",
                "stack traceback",
                "Error executing",
                "Script execution failed",
            )
        ):
            raise RuntimeError(text[:500])
        return text

    def click(self, x, y):
        self.call(
            "user_mouse_input",
            datamodel_type="Client",
            actions=[
                {"action": "moveTo", "x": round(x), "y": round(y)},
                {"action": "mouseButtonClick", "mouse_button": "left"},
            ],
        )

    def key(self, key="E"):
        self.call(
            "user_keyboard_input",
            datamodel_type="Client",
            actions=[
                {"action": "keyDown", "key_code": key},
                {"action": "wait", "wait_time_ms": 110},
                {"action": "keyUp", "key_code": key},
            ],
        )

    def nav(self, p):
        x, y, z = p
        self.call("character_navigation", datamodel_type="Client", x=x, y=y, z=z)

    def listing(self):
        return json.loads(self.lua("""
local rows = {}
for _, p in workspace.City:GetDescendants() do
	if p:IsA("BasePart") and p:FindFirstChild("InteriorDoor") then
		rows[#rows + 1] = {
			p.Name,
			p:GetAttribute("InteriorId"),
			{ p.Position.X, p.Position.Y, p.Position.Z },
			p:GetFullName(),
		}
	end
end
return game.HttpService:JSONEncode(rows)
"""))

    def look(self):
        return self.lua(
            """
local player = game.Players.LocalPlayer
local root = player.Character.HumanoidRootPart
local best = nil
local dist = math.huge
for _, p in workspace:GetDescendants() do
	if p:IsA("ProximityPrompt") and p:GetAttribute("InteriorDoor") and p.Parent:IsA("BasePart") then
		local d = (p.Parent.Position - root.Position).Magnitude
		if d < dist then
			dist, best = d, p.Parent
		end
	end
end
if not best then
	return "absent"
end
local cam = workspace.CurrentCamera
local unit = (best.Position - root.Position) * Vector3.new(1, 0, 1)
if unit.Magnitude < 0.1 then
	return "overlap"
end
local aim = best.Position + Vector3.yAxis * 0.6
local at = root.Position + Vector3.yAxis * 1.55 - unit.Unit * 4.7
cam.CFrame = CFrame.lookAt(at, aim)
return best:GetFullName()
""",
            "Client",
        )

    def welcome(self):
        for button in ("SkipArrival", "ClaimReward"):
            xy = json.loads(
                self.lua(
                    f"""
local pl = game.Players.LocalPlayer
local gui = pl.PlayerGui
local b = gui:FindFirstChild("{button}", true)
if not b or not b:IsA("GuiButton") or not b.Visible then
	return "[]"
end
local v = b.Parent
while v and v ~= gui do
	if v:IsA("GuiObject") and not v.Visible or v:IsA("ScreenGui") and not v.Enabled then
		return "[]"
	end
	v = v.Parent
end
local xy = b.AbsolutePosition + b.AbsoluteSize / 2
return game.HttpService:JSONEncode({{ xy.X, xy.Y }})
""",
                    "Client",
                )
            )
            if xy:
                self.click(*xy)
                time.sleep(0.65)

    def photo(self, name, **camera):
        view = self.call("screen_capture", capture_id="Doors" + name.replace("-", ""), **camera)
        block = next(b for b in view if b["type"] == "image")
        (self.out / (name + ".jpg")).write_bytes(base64.b64decode(block["data"]))

    def room_view(self, room):
        eye, target = CAMERAS[room]
        vector = lambda p: "Vector3.new(" + ",".join(map(str, p)) + ")"
        coords = json.loads(self.lua(f"""
local model = workspace.Interiors[{json.dumps(room)}]
local origin = model.Origin.CFrame
local eye = origin * {vector(eye)}
local target = origin * {vector(target)}
local player = game.Players:GetPlayers()[1]
if workspace.StreamingEnabled then player:RequestStreamAroundAsync(eye, 2) end
return game.HttpService:JSONEncode({{ {{eye.X, eye.Y, eye.Z}}, {{target.X, target.Y, target.Z}} }})
"""))
        self.photo(room + "-eye", camera_position=coords[0], look_at_position=coords[1])

    def room_photos(self, room):
        self.photo(room)
        self.room_view(room)

    def observe_prompts(self):
        # Native PromptShown/PromptHidden observers only. They never trigger a door.
        self.lua("""
if not shared.CityDoorReviewLog then
	local shown = {}
	shared.CityDoorReviewLog = shown
	local service = game:GetService("ProximityPromptService")
	service.PromptShown:Connect(function(prompt)
		if prompt:GetAttribute("InteriorDoor") then shown[prompt] = os.clock() end
	end)
	service.PromptHidden:Connect(function(prompt)
		shown[prompt] = nil
	end)
end
return "observing"
""","Client")

    def exit_view(self, room):
        return json.loads(self.lua("""
local camera = workspace.CurrentCamera
local player = game.Players.LocalPlayer
local model = workspace.Interiors:FindFirstChild(""" + json.dumps(room) + """)
local door = model and model:FindFirstChild("Exit")
local prompt = door and door:FindFirstChild("InteriorExit")
if not prompt then return "{}" end
local point, visible = camera:WorldToViewportPoint(door.Position)
local size = camera.ViewportSize
local builtIn = false
local prompts = player.PlayerGui:FindFirstChild("ProximityPrompts")
for _, panel in (if prompts then prompts:GetChildren() else {}) do
	if panel:IsA("BillboardGui") and panel.Enabled and panel.Adornee
		and (panel.Adornee == door or panel.Adornee:IsDescendantOf(door)) then
		local text = panel:FindFirstChild("ActionText",true)
		builtIn = text and text:IsA("TextLabel") and text.Visible and text.Text == prompt.ActionText
	end
end
local hud = player.PlayerGui:FindFirstChild("InteractionPrompt")
local button = hud and hud:FindFirstChild("Interact")
local screenButton = button and button:IsA("TextButton") and button.Visible and
	string.find(button.Text,prompt.ActionText,1,true) ~= nil
return game.HttpService:JSONEncode({
	projected = visible, shown = shared.CityDoorReviewLog[prompt] ~= nil,
	age = if shared.CityDoorReviewLog[prompt] then os.clock()-shared.CityDoorReviewLog[prompt] else nil,
	nativeLabel = builtIn, screenButton = screenButton,
	action = prompt.ActionText, object = prompt.ObjectText,
	x = point.X / size.X, y = point.Y / size.Y,
	distance = (door.Position - player.Character.HumanoidRootPart.Position).Magnitude,
})
""","Client"))

    def audit(self, row, photos, require_hud=False):
        name, room, _, path = row
        q = json.dumps(path, ensure_ascii=False)
        locate = f"""
local door
for _, o in workspace.City:GetDescendants() do
	if o:GetFullName() == {q} then
		door = o
		break
	end
end
"""
        prefix = """
local player = game.Players:GetPlayers()[1]
local char = assert(player.Character)
local root = char.HumanoidRootPart
"""
        start = json.loads(self.lua(prefix + locate + """
assert(not player:GetAttribute("InteriorId"), "player still inside")
local look = door.CFrame.LookVector * Vector3.new(1, 0, 1)
if look.Magnitude < 0.1 then
	look = Vector3.zAxis
else
	look = look.Unit
end
local pos = door.Position + look * 6.7 + Vector3.yAxis * 0.8
local target = door.Position + look * 3.3
local start = CFrame.lookAt(pos, pos - look)
char:PivotTo(start * root.CFrame:ToObjectSpace(char:GetPivot()))
root.AssemblyLinearVelocity = Vector3.zero
return game.HttpService:JSONEncode({ target.X, target.Y, target.Z })
"""))
        time.sleep(0.55)
        self.nav(start)
        self.look()
        time.sleep(0.25)
        if not require_hud:
            self.welcome()
        self.observe_prompts()
        entry_text = self.lua(locate + 'return door.InteriorDoor.ObjectText')
        if name == "TODO_Porch004_Entrance":
            self.photo("21-porch004-entry")
        self.key()
        stat = ""
        pos = []
        for _ in range(7):
            time.sleep(0.2)
            act = json.loads(self.lua(prefix + """
return game.HttpService:JSONEncode({
	player:GetAttribute("InteriorId") or "",
	{ root.Position.X, root.Position.Y, root.Position.Z },
})
"""))
            stat, pos = act
            if stat == room:
                break
        if stat != room:
            return dict(entry=False, exit=False, observed=stat, position=pos)
        # Measure the ordinary arrival view, without steering the camera or walking
        # toward the exit. Keep at least the server cooldown between the two real E presses.
        arrived = time.monotonic()
        view = {}
        while time.monotonic() - arrived < 2.1:
            time.sleep(.12)
            view = self.exit_view(room)
            button_visible = view.get("screenButton") if require_hud else view.get("screenButton") or view.get("nativeLabel")
            if view.get("projected") and button_visible:
                break
        view["firstVisibleSeconds"] = round(time.monotonic()-arrived,3)
        if room not in photos:
            time.sleep(.32)
            self.photo(room)
            photos.add(room)
        if name == "TODO_Porch004_Entrance":
            self.photo("09-porch004-after-entry")
        time.sleep(max(0, 1.35 - (time.monotonic()-arrived)))
        self.key()
        for _ in range(7):
            time.sleep(0.25)
            stat = self.lua(prefix + """
return player:GetAttribute("InteriorId") or "outside"
""")
            if stat == "outside":
                break
        if stat != "outside":
            time.sleep(0.7)
            self.key()
            time.sleep(0.8)
        result = json.loads(self.lua(prefix + locate + """
return game.HttpService:JSONEncode({
	inside = player:GetAttribute("InteriorId") or "",
	distance = (root.Position - door.Position).Magnitude,
	facing = root.CFrame.LookVector:Dot(door.CFrame.LookVector),
	outward = (root.Position - door.Position):Dot(door.CFrame.LookVector),
})
"""))
        return dict(
            entry=True,
            exit=result["inside"] == "" and result["distance"] <= 8.5
                and result["facing"] > .85 and result["outward"] > 1,
            visible=view.get("projected") and button_visible,
            shownAfter=view["firstVisibleSeconds"],
            exitView=view, entryObject=entry_text,
            **result,
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--studio-id", required=True)
    parser.add_argument(
        "--file", required=True, help="Exact local place filename, including extension"
    )
    parser.add_argument(
        "--room", action="append", help="Limit to selected InteriorId (repeatable)"
    )
    parser.add_argument("--confirm-hud", action="store_true",
        help="Require the in-game action button on every exit and take only the Porch004 evidence photos")
    parser.add_argument("--output", type=Path, default=ROOT / "build/city_v3/door-play")
    args = parser.parse_args()
    out = args.output
    out.mkdir(parents=True, exist_ok=True)
    with StudioMCP() as c:
        play = Play(c, args.studio_id, args.file, out)
        play.welcome()
        rows = play.listing()
        assert rows, "No door prompts have been installed in this session"
        print(f"{len(rows)} registered doors in {args.file}", flush=True)
        photos = set(CAMERAS) if args.confirm_hud else {room for room in CAMERAS if (out / (room + ".jpg")).is_file()}
        tested = set()
        receipts = out / "results.ndjson"
        if receipts.exists():
            for line in receipts.read_text().splitlines():
                record = json.loads(line)
                if (
                    record.get("studio") == args.studio_id
                    and record.get("entry")
                    and record.get("exit")
                    and record.get("visible") and record.get("entryObject")
                ):
                    tested.add(record["door"])
        seen = set()
        first = []
        more = []
        for row in sorted(rows, key=lambda r: (r[0] != "TODO_Porch004_Entrance", r[1], r[0])):
            if row[3] in tested or args.room and row[1] not in args.room:
                continue
            (more if row[1] in seen else first).append(row)
            seen.add(row[1])
        for row in first + more:
            try:
                result = play.audit(row, photos,args.confirm_hud)
            except Exception as exc:
                print(f"{row[3]}: {exc}", flush=True)
                break
            record = {
                **result,
                "door": row[3],
                "room": row[1],
                "studio": args.studio_id,
            }
            print(record, flush=True)
            with receipts.open("a") as f:
                f.write(json.dumps(record, ensure_ascii=False) + "\n")
            if not result["entry"] or not result["exit"] or not result.get("visible") or not result.get("entryObject"):
                print(
                    "Stopped at the first unverified transition; resume after resolving it.",
                    flush=True,
                )
                break
