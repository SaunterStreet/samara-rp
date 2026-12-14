--!strict
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local Theme = require(script.Parent.Parent.ui.Theme)
local Assigned = {}
function Assigned.new(player: Player)
	local high = Instance.new("Highlight")
	high.Name, high.DepthMode, high.FillTransparency, high.OutlineColor =
		"AssignedVehicle", Enum.HighlightDepthMode.Occluded, 0.86, Theme.Colors.HUDAccessory
	high.FillColor = Theme.Colors.HUDAccessory
	high.Enabled = false
	high.Parent = workspace
	local board = Instance.new("BillboardGui")
	board.Name, board.Size, board.StudsOffsetWorldSpace =
		"AssignedVehicleLabel", UDim2.fromOffset(165, 34), Vector3.yAxis * 5.2
	board.AlwaysOnTop, board.MaxDistance, board.Parent = false, 150, player.PlayerGui
	local label = Instance.new("TextLabel")
	label.Size, label.BackgroundColor3, label.TextColor3, label.FontFace, label.TextSize =
		UDim2.fromScale(1, 1), Theme.Colors.HUD, Theme.Colors.HUDText, Theme.Fonts.Strong, 15
	label.BackgroundTransparency, label.BorderSizePixel, label.Parent = 0.08, 0, board
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	local elapsed = 1
	local function update(dt: number)
		elapsed += dt
		if elapsed < 0.75 then
			return
		end
		elapsed = 0
		local character = player.Character
		local human = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local vehicles = workspace:FindFirstChild("Vehicles")
		local closest: Model? = nil
		local at: BasePart? = nil
		local distance = 150
		if
			root
			and human
			and not human.SeatPart
			and not player:GetAttribute("InteriorId")
			and vehicles
		then
			for _, m in vehicles:GetChildren() do
				local kind = m:GetAttribute("VehicleKind")
				if
					not m:IsA("Model")
					or m:GetAttribute("OwnerUserId") ~= player.UserId
					or not kind
					or kind == "Personal"
				then
					continue
				end
				local ch = m:FindFirstChild("Chassis")
				if ch and ch:IsA("BasePart") then
					local d = (root.Position - ch.Position).Magnitude
					if d < distance then
						closest, at, distance = m, ch, d
					end
				end
			end
		end
		high.Adornee, high.Enabled, board.Adornee, board.Enabled =
			closest, closest ~= nil, at, at ~= nil
		if closest then
			label.Text = Text.text(
				if closest:GetAttribute("VehicleKind") == "Work"
					then "Text.7fcf910b6da1"
					else "Text.413509bb2434"
			)
		end
	end
	return {
		update = update,
		destroy = function()
			high:Destroy()
			board:Destroy()
		end,
	}
end
return Assigned
