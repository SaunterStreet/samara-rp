--!strict
local Players = game:GetService("Players")
local Tags = game:GetService("CollectionService")
local Replicated = game:GetService("ReplicatedStorage")
local Text = require(Replicated.Shared.localization.Text)
local Toast = require(script.Parent.Parent.ui.Toast)
local Client = {}
function Client.start()
	local event = Replicated:WaitForChild("FactionNotice", 30)
	if not event or not event:IsA("RemoteEvent") then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "CityServiceNotices", 47, false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function translated(it: Instance)
		local key = it:GetAttribute("FactionTextKey")
		if type(key) ~= "string" then
			return
		end
		if it:IsA("TextLabel") then
			it.Text = Text.text(key)
		elseif it:IsA("ProximityPrompt") then
			it.ObjectText = Text.text(key)
			it.ActionText = Text.text("Faction.Desk")
		end
	end
	local function refresh()
		for _, it in Tags:GetTagged("FactionLocalized") do
			translated(it)
		end
	end
	local localize = Text.changed(refresh)
	local added = Tags:GetInstanceAddedSignal("FactionLocalized"):Connect(translated)
	local message: Frame? = nil
	local conn = event.OnClientEvent:Connect(function(key)
		if type(key) ~= "string" then
			return
		end
		if message and message.Parent then
			message:Destroy()
		end
		message = Toast.create(gui, Text.text("Faction." .. key), 5)
	end)
	gui.Destroying:Connect(function()
		localize()
		added:Disconnect()
		conn:Disconnect()
	end)
	refresh()
end
return Client
