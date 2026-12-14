--!strict
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Text = require(game:GetService("ReplicatedStorage").Shared.localization.Text)
local Bootstrap = {}
function Bootstrap.start()
	local connection = require(script.Parent.Preferences).start()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local stop = require(script.Parent.DisplayBindings).start(Players.LocalPlayer)
	local pseudo: RBXScriptConnection? = nil
	if Run:IsStudio() then
		local function preview()
			Text.setPseudo(gui:GetAttribute("LocalizationPseudo") == true)
		end
		pseudo = gui:GetAttributeChangedSignal("LocalizationPseudo"):Connect(preview)
		preview()
	end
	return function()
		connection:Disconnect()
		stop()
		if pseudo then
			pseudo:Disconnect()
		end
	end
end
return table.freeze(Bootstrap)
