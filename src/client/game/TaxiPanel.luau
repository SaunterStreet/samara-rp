--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Intent-only UI. The server owns booking, positions, fares and work time.
local Panel = {}
local phases = {
	CityWaiting = "Text.f26bf67f2e38",
	Approaching = "Text.5c5db38145a3",
	Requested = "Text.bcb96a081f16",
	Escrow = "Text.14047d4fe978",
	Pickup = "Text.024bde3ddea2",
	Boarding = "Text.a3c6537b9787",
	Driving = "Text.b0a9b1e9e938",
	Payment = "Text.a2e28a306b12",
	Cancel = "Text.e47f0708baa5",
}

function Panel.render(
	parent: Frame,
	panel: string?,
	state: any,
	request: any,
	text: any,
	button: any,
	navigate: any
): boolean
	if panel ~= "Taxi" then
		return false
	end
	local taxi = state.Taxi
	if not taxi or not taxi.Available then
		text(
			parent,
			L10n.text("Text.19876070325b"),
			UDim2.new(1, -36, 0, 150),
			UDim2.fromOffset(18, 65),
			17
		)
		return true
	end
	local list = Instance.new("ScrollingFrame")
	list.Name, list.BackgroundTransparency, list.BorderSizePixel = "TaxiActions", 1, 0
	list.Size, list.Position = UDim2.new(1, -36, 1, -68), UDim2.fromOffset(18, 60)
	list.ScrollBarThickness, list.Parent = 5, parent
	local y = 0
	local function caption(value: string, height: number)
		text(list, value, UDim2.new(1, -10, 0, height), UDim2.fromOffset(0, y), 15)
		y += height + 8
	end
	local function action(name: string, label: string, callback: () -> ())
		button(list, name, label, UDim2.new(1, -10, 0, 46), UDim2.fromOffset(0, y), callback, true)
		y += 54
	end
	local trip = taxi.Trip
	local tip = state.TransportTip
	if not trip and tip and tip.Pending then
		caption(L10n.text("Text.c6f54f42a81b"), 50)
	end
	if not trip and tip and tip.CanTip then
		caption(L10n.text("Text.fbca32a3544b"), 32)
		for _, amount in { 50, 100, 200 } do
			action("Tip_" .. amount, L10n.money(amount), function()
				request("TransportTip", tip.Id .. "|" .. amount)
			end)
		end
	end
	if trip then
		caption(
			L10n.text(phases[trip.State] or "Text.d9368186be17")
				.. "\n"
				.. trip.Destination
				.. L10n.text("Text.19d80d9b63fa")
				.. L10n.money(trip.Fare),
			58
		)
		caption(L10n.text("Text.f06693240f31"), 60)
		action("TaxiCancel", L10n.text("Text.4429ff7edf67"), function()
			request("TaxiCancel", trip.Id)
		end)
		if typeof(trip.Target) == "Vector3" then
			action("TaxiNavigate", L10n.text("Text.2c2ca521ffa0"), function()
				navigate(
					trip.Target,
					if taxi.Shift
						then L10n.text("Text.7e74ef247661")
						else L10n.text("Text.415ce35412ff")
				)
			end)
		end
		if trip.State == "Pickup" or trip.State == "Boarding" then
			action(
				"TaxiBoard",
				if taxi.Shift
					then L10n.text("Text.852a31e1a3f1")
					else L10n.text("Text.329bea92f78d"),
				function()
					request("TaxiBoard", trip.Id)
				end
			)
		elseif trip.State == "Driving" and taxi.Shift then
			action("TaxiFinish", L10n.text("Text.2cd654997925"), function()
				request("TaxiFinish", trip.Id)
			end)
		end
		if trip.State == "Driving" and not taxi.Shift then
			action("TaxiStopRequest", L10n.text("Text.c1dbeffdc414"), function()
				request("TaxiStopRequest", trip.Id)
			end)
		end
	elseif taxi.Shift then
		caption(
			L10n.text("Text.9b9a7f020bea")
				.. state.Career.Pay.Taxi
				.. L10n.text("Text.80c69fa6366a"),
			56
		)
		action("TaxiNpc", L10n.text("Text.e7c325646212"), function()
			request("TaxiNpc")
		end)
		for _, row in taxi.Requests do
			action(
				"Accept_" .. row.Id,
				L10n.text("Text.5b71cbf97659")
					.. row.Destination
					.. " · "
					.. L10n.plural(row.AcceptSeconds or 0, "Second")
					.. L10n.text("Text.0862b2c1e7bc")
					.. L10n.money(row.Fare),
				function()
					request("TaxiAccept", row.Id)
				end
			)
		end
		action("TaxiEnd", L10n.text("Text.6076b998141d"), function()
			request("TaxiEnd")
		end)
	else
		caption(
			L10n.format(
				"Text.4a27778b17fe",
				{ minimum = tostring(taxi.MinimumFare), maximum = tostring(taxi.MaximumFare) }
			),
			82
		)
		for _, row in taxi.Destinations do
			action("Request_" .. row.Id, L10n.text("Text.820d76cbfe73") .. row.Title, function()
				request("TaxiRequest", row.Id)
			end)
		end
		caption(L10n.text("Text.4b6c65bdcae6"), 62)
		action("TaxiHub", L10n.text("Text.9959244448c1"), function()
			navigate(state.TaxiHub, L10n.text("Text.23f3b3936b83"))
		end)
		if taxi.Unlocked then
			action("TaxiStart", L10n.text("Text.b226413b59e7"), function()
				request("TaxiStart")
			end)
		end
	end
	if state.Notice then
		caption(state.Notice, 68)
	end
	list.CanvasSize = UDim2.fromOffset(0, y)
	return true
end

return Panel
