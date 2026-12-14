--!strict
local Mix = require(game:GetService("ReplicatedStorage").Shared.audio.MixSettings)
local Audio = require(script.Parent.AudioController)
local Preferences = {}

function Preferences.new(send: (any) -> ()): any
	local value, waiting = Mix.new(), nil
	local dirty, alive, received = false, true, false
	local sentAt, serial = -math.huge, 0
	local api = {}
	function api.value(): any
		return value
	end
	function api.preview(key: string, n: any)
		if value[key] == n then
			return
		end
		value = table.clone(value)
		value[key] = n
		dirty = true
		Audio.setMix(value)
	end
	function api.commit()
		if not dirty then
			return
		end
		dirty = false
		waiting = value
		serial += 1
		local token = serial
		local function deliver(remaining: number)
			if not alive or token ~= serial or not waiting then
				return
			end
			sentAt = os.clock()
			send(waiting)
			if remaining > 0 then
				task.delay(2, deliver, remaining - 1)
			end
		end
		local delay = sentAt + 0.22 - os.clock()
		if delay > 0 then
			task.delay(delay, deliver, 2)
		else
			deliver(2)
		end
	end
	function api.sync(saved: any)
		if not Mix.valid(saved) then
			return
		end
		if waiting and Mix.equal(saved, waiting) then
			waiting = nil
		end
		if not waiting and not dirty and (not received or not Mix.equal(value, saved)) then
			value = table.clone(saved)
			Audio.setMix(value)
		end
		received = true
	end
	function api.destroy()
		api.commit()
		alive = false
	end
	return api
end
return Preferences
