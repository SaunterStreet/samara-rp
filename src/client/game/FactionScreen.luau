--!strict
local Replicated = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Text = require(Replicated.Shared.localization.Text)
local UI = script.Parent.Parent.ui
local E, Button, Scroll, Theme =
	require(UI.Elements), require(UI.Button), require(UI.PanelScroll), require(UI.Theme)
local Screen = {}
local function t(key: string): string
	return Text.text("Faction." .. key)
end
local function fmt(key: string, values: any): string
	return Text.format("Faction." .. key, values)
end
function Screen.render(body: Frame, w: number, h: number)
	local rpc = Replicated:FindFirstChild("FactionDesk")
	if not rpc or not rpc:IsA("RemoteFunction") then
		E.label(body, t("Unavailable"), 4, 0, w - 8, 50, 16)
		return
	end
	local pane = E.frame(body, "FactionPage", UDim2.new(), UDim2.fromOffset(w, h))
	local status = E.label(
		pane,
		t("Loading"),
		5,
		0,
		w - 10,
		45,
		15,
		Theme.Colors.AccentEdge,
		Theme.Fonts.Strong
	)
	local scroll: ScrollingFrame? = nil
	local busy = false
	local confirm = false
	local read: (string, any?) -> ()
	local function draw(d: any)
		local remembered = if scroll then scroll.CanvasPosition else Vector2.zero
		if scroll then
			scroll:Destroy()
		end
		local area = Scroll.body(pane, 47, w, h - 47, h - 47)
		scroll = area.Parent :: ScrollingFrame
		local y = 0
		local function line(value: string, height: number?, heading: boolean?)
			local b = E.label(
				area,
				value,
				5,
				y,
				w - 20,
				height or 34,
				if heading then 18 else 15,
				if heading then Theme.Colors.Ink else Theme.Colors.Muted,
				if heading then Theme.Fonts.Strong else Theme.Fonts.Body
			)
			b.TextWrapped = true
			y += height or 34
		end
		local function button(id: string, text: string, clicked: () -> (), quiet: boolean?)
			local b = Button.create(
				area,
				text,
				UDim2.fromOffset(3, y),
				UDim2.fromOffset(w - 13, 48),
				clicked,
				quiet
			)
			b.Name = "Faction" .. id
			y += 54
		end
		local function act(id: string, key: string, verb: string, arg: any?, quiet: boolean?)
			button(id, t(key), function()
				read(verb, arg)
			end, quiet)
		end
		local function marker(id: string, key: string, pos: Vector3?)
			if not pos then
				return
			end
			button(id, t(key), function()
				local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
				if pg then
					pg:SetAttribute("NavigationPin", pos)
					status.Text = t("Pin")
				end
			end, true)
		end
		local function update()
			read("Read", nil)
		end
		if d.Patient then
			line(
				t(
					if d.Patient.Aboard
						then "OnBoard"
						elseif d.Patient.Accepted then "Consented"
						else "Crash"
				),
				58,
				true
			)
			if not d.Patient.Accepted then
				act("AcceptCare", "AcceptCare", "AcceptCare")
			end
			act("DeclineCare", "DeclineCare", "DeclineCare", nil, true)
		end
		if d.Role ~= "" then
			line(fmt("Summary", { role = t(d.Role), rank = d.Rank, tasks = d.Tasks }), 43, true)
		end
		if d.Duty then
			local role = d.Duty
			if role == "DPS" then
				line(t("Officers"), 30, true)
				if #d.Drivers == 0 then
					line(t("NoDrivers"), 47)
				end
				for _, driver in d.Drivers do
					local who = driver.Who
					line(
						driver.Name
							.. (if driver.Violation then " · " .. t(driver.Violation) else ""),
						35,
						true
					)
					if not driver.Stopped then
						act("Stop" .. who, "StopButton", "Stop", who)
					else
						if not driver.Still then
							line(t("StopHint"), 46)
						end
						if driver.Docs then
							line(
								fmt("DocStatus", {
									passport = t(
										if driver.Docs.Passport then "Present" else "Missing"
									),
									licence = t(
										if driver.Docs.Licence then "Present" else "Missing"
									),
								}),
								42
							)
						end
						if driver.Still and not driver.Checked then
							act("Inspect" .. who, "InspectButton", "Inspect", who)
						end
						if driver.Still and driver.Checked and driver.Violation then
							act("Fine" .. who, "FineButton", "Fine", who)
						end
						act("Release" .. who, "ReleaseButton", "Release", who, true)
					end
				end
			elseif role == "Clerk" then
				line(t("Applications"), 30, true)
				if #d.Documents == 0 then
					line(t("NoDocuments"), 58)
				end
				for _, q in d.Documents do
					line(q.Name .. " · " .. t(q.Kind), 35, true)
					act("Issue" .. q.Who, "IssueButton", "Issue", q.Who)
				end
			else
				line(t("Calls"), 30, true)
				if #d.Calls == 0 then
					line(t("NoCalls"), 35)
				end
				for _, c in d.Calls do
					line(c.Name, 30, true)
					if c.Boarded then
						act("Deliver" .. c.Who, "DeliverButton", "Deliver", c.Who)
						for _, o in d.Offices do
							if o.Id == "Medic" then
								marker("Clinic", "FindClinic", o.Position)
							end
						end
					else
						marker("Call" .. c.Who, "MarkCall", c.Position)
						if c.Accepted then
							act("Pickup" .. c.Who, "PickUpButton", "PickUp", c.Who)
						else
							line(t("AwaitConsent"))
						end
					end
				end
			end
			button("Refresh", t("Refresh"), update, true)
			if d.Car then
				marker("Car", "FindCar", d.CarPosition)
				if role ~= "Clerk" then
					act(
						"Beacon",
						if d.Beacons then "LightsOff" else "LightsOn",
						"Beacon",
						nil,
						true
					)
				end
			else
				act("Vehicle", "GetVehicle", "Vehicle")
			end
			act("End", "EndShift", "End", nil, true)
		else
			for _, o in d.Offices do
				local id = o.Id
				if d.Role ~= "" and d.Role ~= id then
					continue
				end
				line(
					fmt(
						"OfficeInfo",
						{ role = t(id), level = o.Level, count = o.Count, cap = o.Cap }
					),
					44,
					true
				)
				if o.Near then
					act("Apply" .. id, if d.Role == id then "Resume" else "ApplyAt", "Apply", id)
				else
					marker("Find" .. id, "FindOffice", o.Position)
				end
			end
		end
		act("RP", if d.RP then "RPOn" else "RPOff", "RP", not d.RP, true)
		if d.Protected > 0 then
			line(fmt("Protection", { minutes = math.ceil(d.Protected / 60) }), 40)
		end
		line(t("Complaints"), 38, true)
		if #d.Reports == 0 then
			line(t("NoReports"), 39)
		end
		for _, r in d.Reports do
			button("Report" .. r.Id, fmt("ReportButton", { name = r.Name or t(r.Role) }), function()
				read("Report", r.Id)
			end, true)
		end
		if #d.Log > 0 then
			line(t("Activity"), 32, true)
			for _, row in d.Log do
				local key = if row.Kind:sub(1, 2) == "By" then row.Kind:sub(3) else row.Kind
				line(Text.localDate(row.At, true) .. " · " .. t(key), 43)
			end
		end
		line(t("Rules"), 32, true)
		line(t("Guide"), if w < 420 then 155 else 97)
		if d.Role ~= "" then
			button("Resign", t(if confirm then "ConfirmLeave" else "ResignButton"), function()
				if confirm then
					confirm = false
					read("Resign", nil)
				else
					confirm = true
					draw(d)
				end
			end, true)
		end
		button("Update", t("Refresh"), update, true)
		area.Size = UDim2.fromOffset(w - 5, y)
		local sc = scroll :: ScrollingFrame
		sc.CanvasSize = UDim2.fromOffset(0, y)
		sc.CanvasPosition = Vector2.new(0, math.clamp(remembered.Y, 0, math.max(0, y - (h - 47))))
	end
	read = function(verb, arg)
		if busy or not pane.Parent then
			return
		end
		busy = true
		task.spawn(function()
			local ok, d = pcall(function()
				return rpc:InvokeServer(verb, arg)
			end)
			busy = false
			if not pane.Parent then
				return
			end
			if not ok or type(d) ~= "table" then
				status.Text = t("Unavailable")
				return
			end
			if d.Offices then
				draw(d)
			end
			if d.Code then
				local has, value = pcall(t, d.Code)
				status.Text = if has then value else t("Unavailable")
			elseif d.Duty then
				status.Text = t(d.Duty)
			else
				status.Text = t("Title")
			end
		end)
	end
	local event = Replicated:FindFirstChild("FactionNotice")
	local conn = if event and event:IsA("RemoteEvent")
		then event.OnClientEvent:Connect(function()
			task.delay(0.35, function()
				read("Read")
			end)
		end)
		else nil
	pane.Destroying:Connect(function()
		if conn then
			conn:Disconnect()
		end
	end)
	read("Read")
end
return Screen
