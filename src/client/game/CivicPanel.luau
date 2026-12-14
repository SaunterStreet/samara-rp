--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Intent-only civic/learning UI. Server owns prerequisites, facts and later IDs.
local CivicPanel = {}
local scrollPositions: { [string]: Vector2 } = {}
local lastLater = -math.huge
local nextActions = {
	Delivered = "Text.223c226c0743",
	Passport = "Text.d72016b4df40",
	Bank = "Text.2e6140100865",
	FactoryPaid = "Text.994ab526386e",
	Level2 = "Text.d1b6eea032fc",
	ConstructionPaid = "Text.c84e7a161028",
	Bought = "Text.3c96b7eb5c3e",
	LicenseB = "Text.dcff672d1b04",
	Phone = "Text.0c52e133c1f8",
	CarCourierPaid = "Text.55289c66a9a3",
	SanitationPaid = "Text.a7cc1b979046",
	TaxiRide = "Text.13ddbcd0887e",
	TaxiPaid = "Text.e8dd16b1b3a8",
	TransitRide = "Text.862047e96ca1",
	BusPaid = "Text.92b9729f0e5e",
	PostalPaid = "Text.dcde9f4bdc1f",
	MechanicPaid = "Text.16fc48ca4d26",
	TramRide = "Text.d11dbcbfbce8",
	TrolleyRide = "Text.abf658152d91",
	CityExplorer = "Text.1c01bc326a39",
	FreePlay = "Text.2cebf07b0f6c",
}
local detailHeights = {
	Delivered = 108,
	Bought = 126,
	TaxiRide = 126,
	TaxiPaid = 108,
	TramRide = 108,
	TrolleyRide = 108,
	CityExplorer = 108,
}
local function closeTo(target: any, radius: number): boolean
	local character = game:GetService("Players").LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return typeof(target) == "Vector3"
		and root ~= nil
		and root:IsA("BasePart")
		and (root.Position - target).Magnitude <= radius
end
local function seated(): boolean
	local character = game:GetService("Players").LocalPlayer.Character
	local human = character and character:FindFirstChildOfClass("Humanoid")
	return human ~= nil and human.SeatPart ~= nil
end
function CivicPanel.render(
	parent: Frame,
	panel: string?,
	state: any,
	request: any,
	text: any,
	button: any,
	navigate: any?,
	openPanel: any?
): boolean
	local civic = state.Civic
	if not civic then
		return false
	end
	local definitions = {
		Passport = {
			L10n.text("Text.88af4be216d8"),
			L10n.text("Text.66e289ab86da"),
			"IssuePassport",
			civic.Passport,
		},
		Bank = {
			L10n.text("Text.a937de47dc0d"),
			L10n.text("Text.50dded043b83"),
			"OpenBankAccount",
			civic.Bank,
		},
		PhoneShop = {
			L10n.text("Text.bbb9b9c3ee44"),
			L10n.text("Text.07c590e8e0f8"),
			"BuyPhone",
			civic.Phone,
		},
	}
	local row = definitions[panel]
	if row then
		text(parent, row[1], UDim2.new(1, -36, 0, 40), UDim2.fromOffset(18, 53), 20)
		text(
			parent,
			row[2] .. L10n.text("Text.a0776e52396f") .. tostring(state.Balance) .. "₽",
			UDim2.new(1, -36, 0, 92),
			UDim2.fromOffset(18, 98),
			15
		)
		button(
			parent,
			"CivicConfirm",
			if row[4] then L10n.text("Text.9ad165f75c41") else L10n.text("Text.13d6e6625533"),
			UDim2.new(1, -36, 0, 48),
			UDim2.fromOffset(18, 224),
			function()
				if not row[4] then
					request(row[3])
				end
			end,
			row[4]
		)
		return true
	end
	if panel ~= "Shift" and panel ~= "Phone" and not (panel == "Tutorial" and state.Quest) then
		return false
	end
	local quest = state.Quest
	local key = tostring(panel) .. ":" .. tostring(quest and quest.Id or "shift")
	local list = Instance.new("ScrollingFrame")
	list.Name, list.BackgroundTransparency, list.BorderSizePixel = "CivicActions", 1, 0
	list.Size, list.Position, list.ScrollBarThickness =
		UDim2.new(1, -36, 1, -68), UDim2.fromOffset(18, 60), 5
	list.Parent = parent
	local y = 0
	local function caption(value: string, height: number, color: Color3?)
		text(list, value, UDim2.new(1, -10, 0, height), UDim2.fromOffset(0, y), 15, color)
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
	local function route(target: any, title: string)
		if navigate and typeof(target) == "Vector3" then
			navigate(target, title)
		end
	end
	if panel == "Shift" then
		local factory = state.FactoryJob == true
		local courier = state.Job == true
		local target = if factory then state.Factory else state.Depot
		if factory or courier then
			caption(
				if factory then L10n.text("Text.794dd4451eec") else L10n.text("Text.4230388cf488"),
				26
			)
			caption(
				if state.CourierReturn
					then L10n.text("Text.5eabec02fc4f")
					else L10n.text("Text.befc2c596f26"),
				40
			)
			action("ShiftContinue", L10n.text("Text.ed388195d371"), function()
				if closeTo(target, 16) then
					request(if factory then "OpenFactory" else "OpenDepot")
				else
					route(
						target,
						if factory
							then L10n.text("Text.4f6119609d1a")
							else L10n.text("Text.872ca80f9375")
					)
				end
			end)
			if state.FactoryTask or state.Order then
				caption(L10n.text("Text.d4eb82802c8e"), 65)
			elseif seated() then
				caption(L10n.text("Text.6dea32d0e5fb"), 60)
			else
				action(
					"ShiftEnd",
					if closeTo(target, 16)
						then L10n.text("Text.a334b0b3d922")
						else L10n.text("Text.287f08eb97e6"),
					function()
						if closeTo(target, 16) then
							request(if factory then "FactoryQuit" else "JobQuit")
						else
							route(
								target,
								if factory
									then L10n.text("Text.3046a8fc2b6a")
									else L10n.text("Text.9a98f9b1e7d6")
							)
						end
					end
				)
			end
		else
			caption(L10n.text("Text.a6191d46bd96"), 60)
		end
		if state.Notice then
			caption(state.Notice, 54)
		end
		if openPanel then
			action("ShiftChapters", L10n.text("Text.27ea430d1d58"), function()
				openPanel("Tutorial")
			end)
		end
	else
		if quest then
			caption(quest.Title, 26)
			caption(
				if quest.Id == "FirstJob" and state.Order
					then L10n.text("Text.000969fef192")
					elseif quest.Id == "FirstJob" and state.FactoryTask then L10n.text(
						"Text.ab53d6a4d23b"
					)
					else quest.Text or L10n.text(nextActions[quest.Id] or "Text.ce34160337f8"),
				40
			)
			if (state.FactoryJob or state.Job) and openPanel then
				action("QuestShift", L10n.text("Text.927b2805bda7"), function()
					openPanel("Shift")
				end)
			end
			if quest.Id == "FirstJob" and state.Order then
				action("FirstDeliveryTarget", L10n.text("Text.18b02b9afd99"), function()
					route(state.Order.Target, state.Order.Title)
				end)
			elseif quest.Id == "FirstJob" and state.FactoryTask and openPanel then
				action("FirstFactoryTask", L10n.text("Text.2d0f04079b4c"), function()
					openPanel("Factory")
				end)
			elseif quest.Id == "FirstJob" then
				action(
					"FirstCourier",
					if closeTo(state.Depot, 16)
						then L10n.text("Text.8668c156e5db")
						else L10n.text("Text.f7593ca7ec5c"),
					function()
						if closeTo(state.Depot, 16) then
							request("OpenDepot")
						else
							route(state.Depot, L10n.text("Text.eac1e743afbc"))
						end
					end
				)
				action(
					"FirstFactory",
					if closeTo(state.Factory, 16)
						then L10n.text("Text.69ce9e7d7705")
						else L10n.text("Text.babd80d5a253"),
					function()
						if closeTo(state.Factory, 16) then
							request("OpenFactory")
						else
							route(state.Factory, L10n.text("Text.06629fd2c5d7"))
						end
					end
				)
			elseif typeof(quest.Target) == "Vector3" and navigate then
				action("QuestNavigate", L10n.text("Text.6fa1f5229cc4"), function()
					route(quest.Target, quest.Title)
				end)
			end
			if quest.CanLater == true and quest.Optional == true then
				action("QuestLater", L10n.text("Text.db5ec1b6b5b9"), function()
					if os.clock() - lastLater >= 0.75 then
						lastLater = os.clock()
						request("QuestLater", quest.Id)
					end
				end)
			end
		end
		if state.Notice then
			caption(state.Notice, 54)
		end
		if quest then
			if quest.Available == false then
				caption(L10n.text("Text.c554719920ed"), 54)
			end
			caption(quest.Text, detailHeights[quest.Id] or 90)
			caption(
				L10n.text("Text.4b812644683a")
					.. tostring(quest.CompletedCount or 0)
					.. L10n.text("Text.e029cc4b39ce")
					.. tostring(quest.Total)
					.. " • "
					.. (
						if quest.Optional
							then L10n.text("Text.fac6a88a6860")
							else L10n.text("Text.f3fcba942ff3")
					),
				36
			)
		end
		caption(
			L10n.text("Text.929d8757b6d0")
				.. tostring(state.Career and state.Career.Level or 1)
				.. " • "
				.. L10n.text("Text.5289e700b830"),
			36
		)
		action("PhoneJobs", L10n.text("Text.f325239700d1"), function()
			request("OpenOccupations")
		end)
		if panel == "Phone" and civic.Phone then
			action("TransitDiagram", L10n.text("Text.ffb5de063133"), function()
				local remote = game.ReplicatedStorage:FindFirstChild("TimedRide")
				if remote and remote:IsA("RemoteEvent") then
					remote:FireServer("Map")
				end
			end)
			action("PhoneTaxi", L10n.text("Text.a4a188cb8ad6"), function()
				request("PhoneTaxi")
			end)
		elseif navigate and typeof(state.TaxiHub) == "Vector3" then
			action("FindTaxiOffice", L10n.text("Text.5cacb5f6a099"), function()
				route(state.TaxiHub, L10n.text("Text.23f3b3936b83"))
			end)
		end
		caption(
			if civic.Passport
				then L10n.text("Text.ace337f93178") .. tostring(civic.Number)
				else L10n.text("Text.b49bb1d98136"),
			30
		)
		caption(L10n.text("Text.55e654b52e66"), 26)
		for _, chapter in quest and quest.Chapters or {} do
			local status = if chapter.Done
				then (if chapter.SatisfiedBy and chapter.SatisfiedBy ~= chapter.Id
					then L10n.text("Text.c2f9085e086d")
					else L10n.text("Text.c045c25ac488"))
				elseif chapter.Skipped then L10n.text("Text.16bef2452326")
				elseif not chapter.Unlocked then L10n.text("Text.cc02db89327d")
				elseif chapter.Optional then L10n.text("Text.06bffeab5e04")
				else L10n.text("Text.d2adcf7ff847")
			caption(
				tostring(chapter.Index) .. ". " .. chapter.Title .. "\n" .. status,
				62,
				if chapter.Done then Color3.fromRGB(141, 201, 178) else nil
			)
		end
	end
	list.CanvasSize = UDim2.fromOffset(0, y)
	list.CanvasPosition = scrollPositions[key] or Vector2.zero
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		scrollPositions[key] = list.CanvasPosition
	end)
	return true
end
return CivicPanel
