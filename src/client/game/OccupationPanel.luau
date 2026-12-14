--!strict
local WorkChoice = require(game:GetService("ReplicatedStorage").Shared.civic.WorkChoice)

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

local Panel = {}
local catalog = {
	{
		Id = "MopedCourier",
		NameKey = "Text.ff1c533c616f",
		Level = 1,
		Family = "Core",
		Open = "OpenDepot",
	},
	{
		Id = "Factory",
		NameKey = "Text.375a930de738",
		Level = 1,
		Family = "Core",
		Open = "OpenFactory",
	},
	{
		Id = "construction",
		NameKey = "Text.76528d25af5a",
		Level = 2,
		Family = "Occupation",
	},
	{ Id = "CarCourier", NameKey = "Text.6e6be42c9d97", Level = 2, Family = "Transport" },
	{
		Id = "Sanitation",
		NameKey = "Text.8de278a534da",
		Level = 3,
		Family = "Transport",
	},
	{ Id = "Taxi", NameKey = "Text.fc6544a35eed", Level = 3, Family = "Taxi" },
	{ Id = "Bus", NameKey = "Text.797bedf5c18d", Level = 4, Family = "Transport" },
	{
		Id = "Minibus",
		NameKey = "Text.d7ab07da4b06",
		Level = 4,
		Family = "Transport",
	},
	{ Id = "postal", NameKey = "Text.47cabe21c5a4", Level = 4, Family = "Occupation" },
	{ Id = "mechanic", NameKey = "Text.047ea51dd809", Level = 5, Family = "Occupation" },
	{ Id = "Tram", NameKey = "Text.9543c9fce56e", Level = 6, Family = "Transport" },
	{
		Id = "Trolley",
		NameKey = "Text.ceeaeb7ff87a",
		Level = 6,
		Family = "Transport",
	},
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
	if panel ~= "Occupations" then
		return false
	end
	local list = Instance.new("ScrollingFrame")
	list.Name, list.BackgroundTransparency, list.BorderSizePixel = "OccupationCatalog", 1, 0
	list.Size, list.Position, list.ScrollBarThickness =
		UDim2.new(1, -36, 1, -68), UDim2.fromOffset(18, 60), 5
	list.Parent = parent
	local y = 0
	local function caption(value: string, height: number)
		text(list, value, UDim2.new(1, -10, 0, height), UDim2.fromOffset(0, y), 15)
		y += height + 8
	end
	local function action(
		id: string,
		label: string,
		callback: () -> (),
		enabled: boolean?,
		_compact: boolean?
	)
		local control = button(
			list,
			id,
			label,
			UDim2.new(1, -10, 0, 48),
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
		y += 56
	end
	local function header()
		if state.Notice then
			caption(state.Notice, 70)
		end
		caption(tostring(#catalog) .. L10n.text("Text.9892eb3be527"), 65)
	end
	local current = state.OccupationTask
	if not current then
		header()
	end
	if current then
		-- B-010: поручение и варианты действий — сверху, каталог ниже, иначе
		-- кнопки ответа оказывались за пределами видимой области списка.
		caption(L10n.text("Text.c9032d0f4d33") .. current.Title, 68)
		if current.Progress then
			caption(L10n.text("Text.b7810d674137") .. math.floor(current.Progress * 100) .. "%", 26)
		end
		for i, choice in current.Choices do
			action("WorkChoice" .. i, choice, function()
				request(
					"JobStep",
					WorkChoice.intent(
						current.Id,
						current.Index,
						if current.Progress ~= nil then "Hold" else "Choose",
						i
					)
				)
			end, nil, true)
		end
		if typeof(current.Target) == "Vector3" then
			action("OccupationNavigate", L10n.text("Text.8b79039c07f6"), function()
				navigate(current.Target, current.Title)
			end, nil, true)
		end
		action("EndOccupation", L10n.text("Text.e21b8fb04762"), function()
			request("JobEnd")
		end, nil, true)
		header()
	elseif state.Occupation then
		caption(L10n.text("Text.358453a8c392"), 70)
		action("EndOccupation", L10n.text("Text.ceb3454cd794"), function()
			request("JobEnd")
		end)
	elseif state.TransportWork then
		action("ResumeTransportWork", L10n.text("Text.4c4a8221031f"), function()
			request("OpenTransportWork")
		end)
	elseif state.Taxi and state.Taxi.Shift then
		action("ResumeTaxi", L10n.text("Text.f7c08a562163"), function()
			request("OpenTaxi")
		end)
	end
	local occupations, transports = {}, {}
	for _, row in state.Occupations or {} do
		occupations[row.Id] = row
	end
	for _, row in state.TransportJobs or {} do
		transports[row.Id] = row
	end
	for _, entry in catalog do
		local row, target, available, unlocked = entry, nil, false, false
		if entry.Family == "Core" then
			target = if entry.Id == "MopedCourier" then state.Depot else state.Factory
			available, unlocked = typeof(target) == "Vector3", state.Ready == true
		elseif entry.Family == "Occupation" then
			row = occupations[entry.Id] or entry
			target = state.OccupationTargets and state.OccupationTargets[entry.Id]
			available, unlocked = row.Available == true, row.Unlocked == true
		elseif entry.Family == "Transport" then
			row = transports[entry.Id] or entry
			target = state.TransportTargets and state.TransportTargets[entry.Id]
			available, unlocked = row.Available == true, row.Unlocked == true
		else
			target = state.TaxiHub
			available, unlocked =
				state.Taxi and state.Taxi.Available == true,
				state.Taxi and state.Taxi.Unlocked == true
		end
		local ready = available and unlocked and typeof(target) == "Vector3"
		local kind = if entry.Id == "MopedCourier"
			then "Courier"
			elseif entry.Id == "Factory" then "FactorySort"
			else entry.Id
		local career = state.Career
		if career and career.Ranks and career.Ranks[kind] then
			local rank = career.Ranks[kind]
			caption(L10n.text(rank.Key) .. " (+" .. rank.Bonus .. "%)", 32)
		end
		local suffix = if not available
			then L10n.text("Text.8f342a5b8d89")
			elseif not unlocked then L10n.text("Text.71fd6647bc5c")
			else ""
		action(
			"Occupation_" .. entry.Id,
			(row.Name or L10n.text(entry.NameKey))
				.. L10n.text("Text.817b283349a6")
				.. entry.Level
				.. suffix
				.. " • "
				.. (
					(
						state.Career
						and state.Career.Pay[if entry.Id == "MopedCourier"
							then "Courier"
							elseif entry.Id == "Factory" then "FactorySort"
							else entry.Id]
					)
					or row.PayText
					or L10n.text("Text.3459e8f8951f")
				),
			function()
				if not ready then
					return
				end
				local radius = if entry.Family == "Core"
					then 16
					elseif entry.Family == "Occupation" then 8
					else 10
				if not closeTo(target, radius) then
					navigate(target, L10n.text(entry.NameKey))
				elseif entry.Family == "Core" then
					request(entry.Open)
				elseif entry.Family == "Occupation" then
					request("JobStart", entry.Id)
				elseif entry.Family == "Transport" then
					if row.Lines then
						request("OpenTransportWork")
					else
						request("TransportStart", entry.Id)
					end
				else
					request("TaxiStart")
				end
			end,
			ready
		)
	end
	list.CanvasSize = UDim2.fromOffset(0, y)
	return true
end
return Panel
