--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

local Panel = {}
local scrollPositions: { [string]: Vector2 } = {}
local names = {
	Bus = "Text.7210c3bccbad",
	Minibus = "Text.82dad15d190e",
	Tram = "Text.0f3896cbf7b0",
	Trolley = "Text.4945dacba4c7",
}
local phases = {
	Dwell = "Text.f397144a2e5d",
	Running = "Text.254688bbb125",
	Aborted = "Text.c96370282d3b",
}
local function title(vehicle: any): string
	local name = L10n.text(names[vehicle.Kind] or "Text.20f9adf72966")
	if not vehicle.LineNumber then
		return name
	end
	if vehicle.Kind == "Minibus" then
		name = L10n.text("Text.50c0f977920b")
	end
	return name .. " №" .. vehicle.LineNumber
end

function Panel.render(
	parent: Frame,
	panel: string?,
	state: any,
	request: any,
	text: any,
	button: any,
	navigate: any
): boolean
	if panel ~= "Transit" then
		return false
	end
	local transit = state.Transit
	if not transit then
		text(
			parent,
			L10n.text("Text.b92aa356984e"),
			UDim2.new(1, -36, 0, 90),
			UDim2.fromOffset(18, 65),
			16
		)
		return true
	end
	local list = Instance.new("ScrollingFrame")
	list.Name, list.BackgroundTransparency, list.BorderSizePixel = "TransitActions", 1, 0
	list.Size, list.Position, list.ScrollBarThickness =
		UDim2.new(1, -36, 1, -68), UDim2.fromOffset(18, 60), 5
	list.Parent = parent
	local y = 0
	local function caption(value: string, height: number)
		text(list, value, UDim2.new(1, -10, 0, height), UDim2.fromOffset(0, y), 15)
		y += height + 8
	end
	local function action(name: string, label: string, callback: () -> ())
		button(list, name, label, UDim2.new(1, -10, 0, 46), UDim2.fromOffset(0, y), callback, true)
		y += 54
	end
	action("TransitDiagram", L10n.text("Text.ffb5de063133"), function()
		local remote = game.ReplicatedStorage:FindFirstChild("TimedRide")
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer("Map")
		end
	end)
	local noticeShown = false
	local function notice()
		if state.Notice and not noticeShown then
			caption(state.Notice, 68)
			noticeShown = true
		end
	end
	local ride = transit.Ride
	local scrollKey = if ride then "ride:" .. tostring(ride.Vehicle or ride.Kind) else "vehicles"
	if ride then
		caption(title(ride) .. L10n.text("Text.40ebf9084d8d"), 60)
		if ride.CanExit then
			action(
				"TransitExit",
				if ride.CanComplete
					then L10n.text("Text.7ca839136549")
					else L10n.text("Text.ab5c585a12a7"),
				function()
					request("TransitExit")
				end
			)
		else
			caption(L10n.text("Text.ec673fe7b7aa"), 58)
		end
		notice()
		caption(ride.Notice or L10n.text("Text.53f68dbc626c"), 58)
		if typeof(ride.Target) == "Vector3" then
			action("TransitRoute", L10n.text("Text.75133b632996"), function()
				navigate(ride.Target, L10n.text("Text.065a18f569bf"))
			end)
		end
	else
		caption(L10n.format("Text.1b9f1ff383a0", { fare = L10n.money(transit.Fare) }), 48)
		local vehicles = table.clone(transit.Vehicles)
		local character = game:GetService("Players").LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local function distance(vehicle: any): number
			return if root
					and root:IsA("BasePart")
					and typeof(vehicle.Target) == "Vector3"
				then (root.Position - vehicle.Target).Magnitude
				else math.huge
		end
		local function nearbyBoarding(vehicle: any): boolean
			-- Presentation only; the server still checks the exact supported platform.
			return vehicle.Status == "Dwell" and distance(vehicle) <= 55
		end
		table.sort(vehicles, function(a, b)
			if a.Id == b.Id then
				return false
			end
			if nearbyBoarding(a) ~= nearbyBoarding(b) then
				return nearbyBoarding(a)
			end
			if a.Id == transit.Vehicle then
				return true
			end
			if b.Id == transit.Vehicle then
				return false
			end
			return distance(a) < distance(b)
		end)
		for _, vehicle in vehicles do
			caption(
				title(vehicle)
					.. " • "
					.. L10n.text(phases[vehicle.Status] or "Text.20f9adf72966")
					.. L10n.text("Text.703b3378d4ad")
					.. (vehicle.NextStop or L10n.text("Text.5b0c9408ca5e")),
				58
			)
			if nearbyBoarding(vehicle) then
				action(
					"Board_" .. vehicle.Id,
					L10n.text("Text.459fc5a44345") .. L10n.money(vehicle.Fare or transit.Fare),
					function()
						request("TransitBoard", vehicle.Id)
					end
				)
			end
			notice()
			action("Find_" .. vehicle.Id, L10n.text("Text.8d9698d0ed47"), function()
				navigate(vehicle.Position, title(vehicle))
			end)
		end
		if #transit.Vehicles == 0 then
			caption(L10n.text("Text.9dca632f6126"), 58)
		end
	end
	notice()
	list.CanvasSize = UDim2.fromOffset(0, y)
	list.CanvasPosition = scrollPositions[scrollKey] or Vector2.zero
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		scrollPositions[scrollKey] = list.CanvasPosition
	end)
	return true
end

return Panel
