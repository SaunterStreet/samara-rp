--!strict
local Replicated = game:GetService("ReplicatedStorage")
local Tags = game:GetService("CollectionService")
local Text = require(Replicated.Shared.localization.Text)
local Audio = require(script.Parent.Parent.audio.AudioController)
local Toast = require(script.Parent.Parent.ui.Toast)
local Client = {}
function Client.new(gui: ScreenGui, redraw: () -> ())
	local cached, status, stateVersion = nil, nil, 0
	local working, alive = false, true
	local function request(cmd: string, arg: any?)
		if working then
			return
		end
		local endpoint = Replicated:FindFirstChild("CelebrationAction")
		if not endpoint or not endpoint:IsA("RemoteFunction") then
			status = "Unavailable"
			redraw()
			return
		end
		working = true
		local ok, reply = pcall(endpoint.InvokeServer, endpoint, cmd, arg)
		working = false
		if not alive then
			return
		end
		if ok and reply then
			cached = reply
			status = reply.Status or (if cmd == "Read" then status else nil)
		elseif cmd ~= "Read" then
			status = "Wait"
		end
		redraw()
	end
	local con: RBXScriptConnection?
	local child: RBXScriptConnection?
	local showingToast: Frame?
	local function connect(remote: Instance)
		if con or remote.Name ~= "CelebrationNotice" or not remote:IsA("RemoteEvent") then
			return
		end
		con = remote.OnClientEvent:Connect(function(mode, extra)
			if mode == "Music" then
				if
					typeof(extra) == "Instance"
					and extra:IsA("BasePart")
					and Tags:HasTag(extra, "SamaraCelebrationMusic")
				then
					task.spawn(function()
						for _, pitch in { 1, 1.25, 1.5, 1.25, 1.67 } do
							if not alive or not extra.Parent then
								break
							end
							Audio.play("BoardChime", extra, 0.35, pitch)
							task.wait(0.48)
						end
					end)
				end
				return
			end
			if mode == "Invited" and typeof(extra) == "string" then
				if showingToast then
					showingToast:Destroy()
				end
				showingToast = Toast.create(
					gui,
					Text.format("Party.Notification", { kind = Text.text("Party." .. extra) }),
					6
				)
			end
			stateVersion += 1
			local version = stateVersion
			task.delay(0.35, function()
				if alive and version == stateVersion and gui:GetAttribute("PartyReading") then
					request("Read")
				end
			end)
		end)
	end
	child = Replicated.ChildAdded:Connect(connect)
	local found = Replicated:FindFirstChild("CelebrationNotice")
	if found then
		connect(found)
	end
	local api = {}
	function api.open()
		status = nil
		gui:SetAttribute("PartyReading", true)
		task.defer(request, "Read")
	end
	function api.draw(label: any, button: any)
		if status then
			label(Text.text("Party." .. status))
		end
		if not cached then
			label(Text.text("Party.Loading"))
			return
		end
		local active = cached.Current
		if active then
			label(Text.text("Party." .. active.Kind) .. " · " .. active.Name)
			label(Text.format("Party.GuestList", { names = table.concat(active.Guests, ", ") }))
			if active.Kind ~= "Housewarming" then
				label(Text.text("Party.Route"))
			end
			button("PartyCheer", "Party.Play", function()
				request("Cheer")
			end)
			button("PartyLeave", if active.Host then "Party.End" else "Party.Leave", function()
				request("Leave")
			end)
			if active.Host then
				for _, peer in active.Peers or {} do
					local b = button("PartyInvite_" .. peer.Id, "Party.Invite", function()
						request("Invite", peer.Id)
					end)
					b.Text = Text.format("Party.Invite", { name = peer.Name })
				end
			end
		else
			for _, invite in cached.Invites do
				label(
					Text.format(
						"Party.From",
						{ kind = Text.text("Party." .. invite.Kind), name = invite.Name }
					)
				)
				button("PartyAccept_" .. invite.Id, "Party.Accept", function()
					request("Accept", invite.Id)
				end)
				button("PartyDecline_" .. invite.Id, "Party.Decline", function()
					request("Decline", invite.Id)
				end)
			end
			label(Text.text("Party.HostHint"))
			for _, kind in { "Housewarming", "Wedding", "FamilyDay", "Courtyard" } do
				button("PartyCreate_" .. kind, "Party." .. kind, function()
					request("Create", kind)
				end)
			end
		end
	end
	function api.destroy()
		alive = false
		if child then
			child:Disconnect()
		end
		if con then
			con:Disconnect()
		end
	end
	return api
end
return Client
