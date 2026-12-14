"""Catch touch-target constructor failures that prevent the client HUD from starting."""
import re
from pathlib import Path

ui = Path("src/client/ui")
theme = (ui / "Theme.luau").read_text()
factory = (ui / "Button.luau").read_text()
controls = Path("src/client/vehicle/DrivingControls.luau").read_text()
minimum = int(re.search(r"Touch\s*=\s*\{\s*Minimum\s*=\s*(\d+)", theme)[1])
assert "size.Y.Offset >= Theme.Touch.Minimum" in factory
# make() passes its dimensions directly to the same Button.create used at bootstrap.
assert re.search(r"Button\.create\(parent,\s*\x22\x22,\s*UDim2\.new\(\),\s*UDim2\.fromOffset\(w, h\)", controls)
calls = re.findall(r"\bmake\((?:canvas|popup),\s*([^,]+),\s*[^,]+,\s*(\d+),\s*(\d+),", controls)
assert len(calls) == controls.count("make(canvas,") + controls.count("make(popup,") > 0
for name, width, height in calls:
    assert min(int(width), int(height)) >= minimum, f"{name} has a {width}×{height} target, requires {minimum}"
print(f"PASS driving HUD bootstrap: {len(calls)} control constructors satisfy the {minimum}px button minimum")

# The automatic calendar waits at UTC rollover until the driver releases the vehicle's controls.
controller = Path("src/client/vehicle/VehicleController.luau").read_text()
hud = Path("src/client/game/GameplayHUD.luau").read_text()
driving_attribute = re.search(r'player\.PlayerGui:SetAttribute\("([^"]+)", active\)', controller)[1]
before_open = hud[hud.index("and offeredDay ~= today.Day"):hud.index('openPage("LoginGift")')]
assert f'not player.PlayerGui:GetAttribute("{driving_attribute}")' in before_open, "Login gift can interrupt driving"
print("PASS automatic login calendar respects the live driver-controls flag")
