--!strict
-- Independent of the physical one-finger A06 drive. Verify touch identity, deadband
-- and releasing a held drag before the dedicated steering button takes ownership.
local ped = require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.vehicle.PedalDrag)
local events = {}
local control = ped.create(function(name: string, state: Enum.UserInputState, _: any)
	table.insert(events, name .. "/" .. state.Name)
end)
local finger: any = { UserInputType = Enum.UserInputType.Touch, Position = Vector3.new(101, 80, 0) }
local second: any = { UserInputType = Enum.UserInputType.Touch, Position = Vector3.new(30, 80, 0) }
local art = Instance.new("Frame")
control.begin(finger, art)
control.move(second)
control.finish(second)
finger.Position = Vector3.new(110, 80, 0)
control.move(finger)
assert(#events == 0, "Pointer jitter or another finger turned the vehicle")
finger.Position = Vector3.new(116, 80, 0)
control.move(finger)
assert(events[1] == "PrototypeRight/Begin" and art.Rotation == 24, "Pedal drag did not steer")
finger.Position = Vector3.new(111, 80, 0)
control.move(finger)
assert(#events == 1, "Jitter ended an active turn")
finger.Position = Vector3.new(107, 80, 0)
control.move(finger)
assert(events[2] == "PrototypeRight/End" and art.Rotation == 0, "Recentering left steering latched")
finger.Position = Vector3.new(79, 80, 0)
control.move(finger)
control.finish(nil) -- a dedicated arrow was pressed.
control.move(finger)
assert(
	events[3] == "PrototypeLeft/Begin" and events[4] == "PrototypeLeft/End",
	"Dedicated steering did not take over"
)
assert(#events == 4 and art.Rotation == 0, "First thumb resumed steering without a new pedal press")
art:Destroy()
return "PASS separate finger identity, jitter, both turns, full handoff and recenter"
