--!strict
-- A slim light pillar over the current goal, visible across the city, with a pulsing
-- ring on the ground. The round goal pin and the green arrows on the road do the talking.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Theme = require(script.Parent.Parent.ui.Theme)

local Beacon = {}

local HEIGHT = 70

function Beacon.start(): () -> ()
	local player = Players.LocalPlayer
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	local model = Instance.new("Model")
	model.Name = "LocalQuestBeacon"
	local beam = Instance.new("Part")
	beam.Name = "Column"
	beam.Shape = Enum.PartType.Cylinder
	beam.Size = Vector3.new(HEIGHT, 1.3, 1.3)
	beam.Material = Enum.Material.Neon
	beam.Color = Theme.Colors.HUDAccessory
	beam.Transparency = 0.55
	beam.Anchored, beam.CanCollide, beam.CanTouch, beam.CanQuery, beam.CastShadow =
		true, false, false, false, false
	beam.Parent = model
	local ring = Instance.new("Part")
	ring.Name = "Ring"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.2, 9, 9)
	ring.Material = Enum.Material.Neon
	ring.Color = Theme.Colors.HUDAccessory
	ring.Transparency = 0.35
	ring.Anchored, ring.CanCollide, ring.CanTouch, ring.CanQuery, ring.CastShadow =
		true, false, false, false, false
	ring.Parent = model
	local clock = 0
	local conn = Run.RenderStepped:Connect(function(dt)
		clock += dt
		local target = pg:GetAttribute("NavigationPin") or pg:GetAttribute("QuestMarkerPosition")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local show = typeof(target) == "Vector3"
			and target.Y > -150
			and root ~= nil
			and root:IsA("BasePart")
			and player:GetAttribute("InteriorId") == nil
			and pg:GetAttribute("ArrivalActive") ~= true
			and pg:GetAttribute("WelcomeTourActive") ~= true
		if show then
			local goal = target :: Vector3
			local near = ((root :: BasePart).Position - goal) * Vector3.new(1, 0, 1)
			-- Hide once the player is at the door; the prompt takes over there.
			show = near.Magnitude > 10
			if show then
				local base = Vector3.new(goal.X, goal.Y, goal.Z)
				local fade = math.clamp((near.Magnitude - 10) / 30, 0, 1)
				beam.Transparency = 1 - 0.3 * fade
				beam.CFrame = CFrame.new(base + Vector3.yAxis * (HEIGHT / 2))
					* CFrame.Angles(0, 0, math.rad(90))
				local pulse = 0.5 + 0.5 * math.sin(clock * 3)
				ring.Size = Vector3.new(0.2, 7 + pulse * 4, 7 + pulse * 4)
				ring.Transparency = 0.25 + 0.5 * pulse
				ring.CFrame = CFrame.new(base + Vector3.yAxis * 0.4)
					* CFrame.Angles(0, 0, math.rad(90))
			end
		end
		if show and model.Parent == nil then
			model.Parent = workspace.CurrentCamera
		elseif not show and model.Parent ~= nil then
			model.Parent = nil
		end
	end)
	return function()
		conn:Disconnect()
		model:Destroy()
	end
end

return Beacon
