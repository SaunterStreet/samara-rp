--!strict
local Collection = game:GetService("CollectionService")
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local Board = {}
function Board.place(city: Instance)
	local markers = city:FindFirstChild("Markers")
	local desks = markers and markers:FindFirstChild("Desk")
	if not desks or city:FindFirstChild("WeeklyDepotBoard") then
		return
	end
	local marker: BasePart? = nil
	for _, desk in desks:GetChildren() do
		if desk:IsA("BasePart") and desk:GetAttribute("Id") == "Tram" then
			marker = desk
			break
		end
	end
	if not marker then
		return
	end
	local site = marker.CFrame * Vector3.new(-6, 0, -1.3)
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { desks.Parent :: Instance }
	ray.RespectCanCollide = true
	local ground = workspace:Raycast(site + Vector3.yAxis * 4, -Vector3.yAxis * 30, ray)
	local forward = marker.CFrame.LookVector * Vector3.new(1, 0, 1)
	if not ground or forward.Magnitude < 0.01 then
		return
	end
	local model = Instance.new("Model")
	model.Name, model.ModelStreamingMode = "WeeklyDepotBoard", Enum.ModelStreamingMode.Atomic
	local frame = CFrame.lookAt(ground.Position, ground.Position + forward)
	local function part(name: string, size: Vector3, offset: Vector3, color: Color3): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame = name, size, frame * CFrame.new(offset)
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.Material, p.Color, p.Parent = Enum.Material.Metal, color, model
		return p
	end
	local dark = Color3.fromRGB(32, 60, 61)
	for _, x in { -4.85, 4.85 } do
		part("Stand", Vector3.new(0.25, 7.4, 0.28), Vector3.new(x, 3.7, 0.13), dark)
	end
	local panel = part("Standings", Vector3.new(11.4, 6.35, 0.28), Vector3.new(0, 5.05, 0), dark)
	local read = Instance.new("ProximityPrompt")
	read.Name = "ReadWeeklyBoard"
	read.ActionText = Text.source("Weekly.Read")
	read.ObjectText = Text.source("Weekly.Title")
	read.MaxActivationDistance, read.RequiresLineOfSight = 7, false
	read.Parent = panel
	Collection:AddTag(panel, "SamaraWeeklyBoard")
	model.Parent = city
end
return table.freeze(Board)
