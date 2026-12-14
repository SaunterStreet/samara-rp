--!strict
local Player = game:GetService("Players").LocalPlayer
local localization = game:GetService("ReplicatedStorage"):WaitForChild("Shared").localization
local Text = require(localization.Text)
local Locale = require(localization.LocaleRules)
local Preferences = {}
local saved = "auto"
local pending: string? = nil
local profileGeneration, receivedRevision = -1, -1
local serial, lastSent = 0, -math.huge
local send: ((string) -> ())? = nil

local function apply()
	Text.setLocale(Locale.select(pending or saved, Player.LocaleId))
	if Player:GetAttribute("InterfaceLocale") ~= Text.locale() then
		Player:SetAttribute("InterfaceLocale", Text.locale())
	end
end
function Preferences.start()
	apply()
	return Player:GetPropertyChangedSignal("LocaleId"):Connect(apply)
end
function Preferences.connect(sink: (string) -> ())
	send = sink
end
function Preferences.sync(value: any, revision: number?, generation: number?)
	if not Locale.valid(value) then
		return
	end
	local profile, incoming = generation or 0, revision or 0
	if
		profile < profileGeneration
		or (profile == profileGeneration and incoming < receivedRevision)
	then
		return
	end
	if profile ~= profileGeneration then
		if profileGeneration >= 0 then
			pending = nil
			serial += 1
		end
		profileGeneration = profile
	end
	receivedRevision = incoming
	if value == pending then
		pending = nil
	end
	saved = value
	apply()
end
function Preferences.select(value: string)
	if not Locale.valid(value) or value == (pending or saved) then
		return
	end
	pending = value
	serial += 1
	local token = serial
	apply()
	local function deliver(retries: number)
		if token ~= serial or pending ~= value or not send then
			return
		end
		lastSent = os.clock()
		send(value)
		if retries > 0 then
			task.delay(2, deliver, retries - 1)
		end
	end
	if os.clock() - lastSent >= 0.28 then
		deliver(2)
	else
		task.delay(lastSent + 0.28 - os.clock(), deliver, 2)
	end
end
return Preferences
