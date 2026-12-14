--!strict
local WorkChoice = require(game:GetService("ReplicatedStorage").Shared.civic.WorkChoice)

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Intent-only controls; task identity, choices, timing and pay remain server-owned.
local Panel = {}
local names = {
	CarCourier = "Text.6e6be42c9d97",
	Sanitation = "Text.8de278a534da",
	Bus = "Text.c6eb57fa23d2",
	Minibus = "Text.d87bd985cdd3",
	Tram = "Text.0f3896cbf7b0",
	Trolley = "Text.4945dacba4c7",
}
local function closeTo(target: any, radius: number): boolean
	local character = game:GetService("Players").LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return typeof(target) == "Vector3"
		and root ~= nil
		and root:IsA("BasePart")
		and (root.Position - target).Magnitude <= radius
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
	if panel ~= "TransportWork" then
		return false
	end
	local list = Instance.new("ScrollingFrame")
	list.Name, list.Size, list.Position =
		"TransportActions", UDim2.new(1, -36, 1, -68), UDim2.fromOffset(18, 60)
	list.BackgroundTransparency, list.BorderSizePixel, list.ScrollBarThickness = 1, 0, 5
	list.Parent = parent
	local y = 0
	local function caption(value: string, height: number)
		text(list, value, UDim2.new(1, -10, 0, height), UDim2.fromOffset(0, y), 15)
		y += height + 8
	end
	local function action(id: string, label: string, callback: () -> (), enabled: boolean?)
		local control = button(
			list,
			id,
			label,
			UDim2.new(1, -10, 0, 46),
			UDim2.fromOffset(0, y),
			function()
				if enabled ~= false then
					callback()
				end
			end,
			true
		)
		if enabled == false then
			control.Active, control.AutoButtonColor, control.TextTransparency = false, false, 0.4
		end
		y += 54
	end
	if state.Notice then
		caption(state.Notice, 70)
	end
	local work = state.TransportWork
	if work then
		caption(
			L10n.text(names[work.Kind] or "Text.20f9adf72966") .. L10n.text("Text.772b6cb46af0"),
			32
		)
		local current = work.Task
		if current then
			caption(current.Title, 65)
			caption(
				L10n.text("Text.94ea59612aed")
					.. current.Stop
					.. "/"
					.. current.Count
					.. " • "
					.. (current.PayText or L10n.text("Text.3871d48d9441")),
				36
			)
			if current.Progress then
				caption(
					L10n.text("Text.b7810d674137") .. math.floor(current.Progress * 100) .. "%",
					26
				)
			end
			if typeof(current.Target) == "Vector3" then
				action("TransportNavigate", L10n.text("Text.d8be30341e9c"), function()
					navigate(current.Target, current.Title)
				end)
			end
			for i, choice in current.Choices or {} do
				action("TransportChoice" .. i, choice, function()
					request(
						"TransportAct",
						WorkChoice.intent(current.Id, current.Index, current.Stage, i)
					)
				end)
			end
			if current.Stage == "Payment" then
				action("TransportRetry", L10n.text("Text.bd7ad03de608"), function()
					request(
						"TransportAct",
						WorkChoice.intent(current.Id, current.Index, "Payment", 1)
					)
				end)
			end
		else
			caption(L10n.text("Text.1fc334dff750"), 60)
			action("TransportNext", L10n.text("Text.911b9ef8dfdf"), function()
				request("TransportNext")
			end)
		end
		if typeof(state.TransportVehiclePosition) == "Vector3" then
			action("TransportFindVehicle", L10n.text("Text.063dd13001b4"), function()
				navigate(state.TransportVehiclePosition, L10n.text("Text.c2a0e570f67d"))
			end)
		end
		action("TransportEnd", L10n.text("Text.15827971bd40"), function()
			request("TransportEnd")
		end)
	else
		caption(L10n.text("Text.240da7ce7156"), 70)
		for _, row in state.TransportJobs or {} do
			local target = state.TransportTargets and state.TransportTargets[row.Id]
			local available, unlocked = row.Available == true, row.Unlocked == true
			if row.Lines and available and unlocked and closeTo(target, 10) then
				caption(row.Name .. " • " .. row.PayText, 38)
				for _, line in row.Lines do
					action(
						"Hire_" .. line.Id,
						"№" .. line.Number .. "  " .. line.From .. " — " .. line.To,
						function()
							request("TransportStart", line.Id)
						end
					)
				end
				continue
			end
			action(
				"TransportHire" .. row.Id,
				row.Name
					.. L10n.text("Text.817b283349a6")
					.. row.Level
					.. " • "
					.. (row.PayText or L10n.text("Text.3459e8f8951f"))
					.. (
						if not available
							then L10n.text("Text.8f342a5b8d89")
							elseif not unlocked then L10n.text("Text.5b3e424a7cbe")
							else ""
					),
				function()
					if closeTo(target, 10) then
						request("TransportStart", row.Id)
					elseif typeof(target) == "Vector3" then
						navigate(target, row.Name)
					end
				end,
				available and unlocked and typeof(target) == "Vector3"
			)
		end
	end
	list.CanvasSize = UDim2.fromOffset(0, y)
	return true
end
return Panel
