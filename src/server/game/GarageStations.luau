--!strict
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local Rules = require(script.Parent.CarFinishRules)
local Stations = {}
local function controls(marker: Instance): boolean
	local parent = marker.Parent
	return parent ~= nil and (parent.Name == "HomeGarage" or parent.Name == "GarageWorkshop")
end
function Stations.access(player: Player, data: any, marker: Instance): (boolean, string)
	local city = workspace:FindFirstChild("City")
	local markers = city and city:FindFirstChild("Markers")
	if
		not markers
		or not marker:IsA("BasePart")
		or not controls(marker)
		or marker.Parent.Parent ~= markers
	then
		return false, "Unavailable"
	end
	local char = player.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	local foot = char and char:FindFirstChild("HumanoidRootPart")
	if
		not foot
		or not foot:IsA("BasePart")
		or not human
		or human.Health <= 0
		or human.SeatPart
		or player:GetAttribute("InteriorId")
		or (foot.Position - marker.Position).Magnitude > 15
	then
		return false, "TooFar"
	end
	if
		marker.Parent.Name == "HomeGarage"
		and not Rules.ownsGarage(
			data,
			marker:GetAttribute("HomeId"),
			marker:GetAttribute("OwnerUserId"),
			player.UserId,
			os.time()
		)
	then
		return false, Text.source("Garage.Private")
	end
	return true, "Opened"
end
function Stations.bays(marker: Instance): { CFrame }
	local frames = {}
	for _, child in marker:GetChildren() do
		if
			child:IsA("Attachment")
			and (child.Name == "VehicleBay" or child.Name:match("^VehicleBay%d+$"))
		then
			table.insert(frames, child.WorldCFrame + Vector3.yAxis * 3.3)
		end
	end
	return frames
end
function Stations.bind(open: (Player, BasePart) -> ())
	local city = workspace:FindFirstChild("City")
	local markers = city and city:FindFirstChild("Markers")
	if not markers then
		return
	end
	local function attach(marker: Instance)
		if
			not marker:IsA("BasePart")
			or not controls(marker)
			or marker.Parent.Parent ~= markers
			or marker:FindFirstChild("VehicleWorkshop")
		then
			return
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ActionText, prompt.ObjectText =
			"VehicleWorkshop",
			Text.source("Garage.Workshop"),
			Text.source(if marker.Parent.Name == "HomeGarage" then "Garage.Home" else "Garage.Coop")
		if marker.Parent.Name == "HomeGarage" then
			prompt:SetAttribute("PromptOwnerId", marker:GetAttribute("OwnerUserId"))
		end
		prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 10, false
		prompt.Triggered:Connect(function(player)
			open(player, marker)
		end)
		prompt.Parent = marker
	end
	for _, kind in { "GarageWorkshop", "HomeGarage" } do
		local group = markers:FindFirstChild(kind)
		if group then
			for _, marker in group:GetChildren() do
				attach(marker)
			end
		end
	end
	markers.DescendantAdded:Connect(attach)
end
return Stations
