"""Record the first station view, nonmodal reward and a real click in a fresh local Play.

Start as the Play client opens, before moving the player or claiming the reward.
Output contains the Studio captures, their viewport coordinates and the subsequent
server acknowledgement. This test neither opens a place nor resets its profile.
"""

import argparse
import json
import time
from pathlib import Path

from interior_doors import Play, StudioMCP, studios


SCREEN = """
local camera = workspace.CurrentCamera
local player = game.Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui", 5)
local button = gui:FindFirstChild("ClaimReward", true)
local entries = game.ReplicatedStorage:FindFirstChild("InteriorEntrances")
local station = entries and entries:FindFirstChild("Station")
local target = station and station.Value
local point, onscreen
if target then point, onscreen = camera:WorldToViewportPoint(target + Vector3.yAxis * 4) end
local badge = gui:FindFirstChild("ArrivalReward", true)
local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
return game.HttpService:JSONEncode({
    clock = workspace.DistributedGameTime, arrival = gui:GetAttribute("ArrivalActive"),
    camera = tostring(camera.CFrame), look = tostring(camera.CFrame.LookVector),
    player = root and tostring(root.Position), stationOnscreen = onscreen,
    target = target and tostring(target), x = point and point.X / camera.ViewportSize.X,
    y = point and point.Y / camera.ViewportSize.Y, claim = button and button.Visible or false,
    modal = gui:FindFirstChild("RewardOverlay", true) ~= nil,
    badge = badge and {badge.AbsolutePosition.X, badge.AbsolutePosition.Y, badge.AbsoluteSize.X, badge.AbsoluteSize.Y},
    viewport = {camera.ViewportSize.X, camera.ViewportSize.Y},
})
"""

OBSERVE = """
local state = assert(game.ReplicatedStorage:WaitForChild("GameState", 10))
shared.CityReviewReceipts = {}
state.OnClientEvent:Connect(function(packet)
    local arrival = false
    for _, reward in packet.QuestRewards or {} do
        if reward.Id == "Arrival" then arrival = true end
    end
    table.insert(shared.CityReviewReceipts, {time = workspace.DistributedGameTime, arrival = arrival})
end)
return "observing"
"""

BUTTON = """
local button = assert(game.Players.LocalPlayer.PlayerGui:FindFirstChild("ClaimReward", true))
local center = button.AbsolutePosition + button.AbsoluteSize / 2
return game.HttpService:JSONEncode({
    x = center.X, y = center.Y, height = button.AbsoluteSize.Y, priorPackets = #shared.CityReviewReceipts,
})
"""

RECEIPT = """
local button = game.Players.LocalPlayer.PlayerGui:FindFirstChild("ClaimReward", true)
return game.HttpService:JSONEncode({history = shared.CityReviewReceipts, visible = button and button.Visible or false})
"""


def read_until(play, readings, predicate, seconds):
    deadline = time.monotonic() + seconds
    while True:
        sample = json.loads(play.lua(SCREEN, "Client"))
        readings.append(sample)
        if predicate(sample):
            return sample
        if time.monotonic() >= deadline:
            raise AssertionError(f"Timed out waiting for station or reward: {sample}")
        time.sleep(0.15)


def review(play, output):
    samples = []
    play.lua(OBSERVE, "Client")
    try:
        opened = read_until(play, samples, lambda s: s.get("player") and s.get("target") and not s.get("arrival") and s.get("stationOnscreen"), 8)
        assert not opened["modal"] and not opened["claim"], f"Missed first unobscured station view: {opened}"
        play.photo("20-spawn-native")
        reward = read_until(play, samples, lambda s: s.get("claim") and s.get("badge"), 10)
        assert reward["stationOnscreen"] and not reward["modal"], reward
        x, y, width, height = reward["badge"]
        cx, cy = (dimension / 2 for dimension in reward["viewport"])
        assert not (x <= cx <= x + width and y <= cy <= y + height), reward
        play.photo("20-spawn-with-receipt")
    finally:
        (output / "spawn-final.json").write_text(json.dumps(samples, indent=2))

    button = json.loads(play.lua(BUTTON, "Client"))
    assert button["height"] >= 48, button
    play.click(button["x"], button["y"])
    deadline = time.monotonic() + 6
    while True:
        receipt = json.loads(play.lua(RECEIPT, "Client"))
        packets = receipt["history"][button["priorPackets"]:]
        if not receipt["visible"] and packets and not packets[-1]["arrival"]:
            break
        if time.monotonic() >= deadline:
            raise AssertionError(f"No server acknowledgement after the real click: {receipt}")
        time.sleep(0.15)
    (output / "arrival-click.json").write_text(json.dumps({"button": button, **receipt}, indent=2))
    print(f"Station visible at {opened['clock']:.2f}s; reward at {reward['clock']:.2f}s; real click acknowledged")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--studio-id", required=True)
    parser.add_argument("--file", required=True)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--wait-for-play", action="store_true", help="Arm in Edit and watch for the same local place to start")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    with StudioMCP() as bridge:
        if args.wait_for_play:
            deadline = time.monotonic() + 180
            while True:
                row = next((r for r in studios(bridge) if r.get("id") == args.studio_id), {})
                if row.get("file") and row["file"] != args.file or row.get("persistedToCloud"):
                    raise RuntimeError(f"Unexpected Studio place: {row}")
                if row.get("mode") == "Play" and row.get("file") == args.file:
                    break
                if time.monotonic() > deadline:
                    raise TimeoutError("The selected local Studio did not enter Play")
                time.sleep(.08)
        review(Play(bridge, args.studio_id, args.file, args.output), args.output)
