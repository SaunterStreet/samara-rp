--!strict
local Calendar = require(game.ReplicatedStorage.Shared.world.WeekendCalendar)
local Season = require(game.ReplicatedStorage.Shared.world.SeasonCalendar)
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local Rules = require(script.Parent.SeasonGiftRules)
local giftKeys = {
	WinterGlobe = "Winter.ReceivedGlobe",
	WinterPine = "Winter.ReceivedPine",
	WinterLantern = "Winter.ReceivedLantern",
	Already = "Winter.Already",
	Full = "Winter.Full",
}
local Service = {}
function Service.bind(parcel: BasePart, profiles: any, publish: (Player, string) -> ())
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText, prompt.ObjectText =
		"OpenWinterGift", Text.source("Winter.Open"), Text.source("Winter.Tree")
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 9, false
	local busy = {}
	local function allowed(p: Player): boolean
		local c = p.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local root = c and c:FindFirstChild("HumanoidRootPart")
		return parcel:IsDescendantOf(workspace)
			and root ~= nil
			and root:IsA("BasePart")
			and h ~= nil
			and Rules.atTree(
				p:GetAttribute("InteriorId") == nil,
				h.Health,
				h.SeatPart ~= nil,
				(root.Position - parcel.Position).Magnitude
			)
	end
	prompt.Triggered:Connect(function(p)
		if busy[p] or not allowed(p) then
			return
		end
		local now = Calendar.now()
		local season = Season.at(now, nil)
		if season.GiftDay == 0 then
			return
		end
		busy[p] = true
		local done, err = pcall(function()
			local profile = profiles:get(p.UserId)
			if not profile then
				return
			end
			local marker = profile.SeasonalGifts
			if
				marker
				and marker.Year == season.Year
				and bit32.band(marker.Days, bit32.lshift(1, season.Day - 1)) ~= 0
			then
				publish(p, Text.source(giftKeys.Already))
				return
			end
			local ok, message = profiles:apply(
				p.UserId,
				"holiday:" .. season.Year .. "-" .. season.Day,
				function(d)
					local actual = Calendar.now()
					if not allowed(p) or math.floor(actual / 86400) ~= math.floor(now / 86400) then
						return false, "Stale"
					end
					return Rules.claim(d, actual)
				end
			)
			local key = if ok and message == "Replayed" then giftKeys.Already else giftKeys[message]
			if key and p.Parent then
				publish(p, Text.source(key))
			end
		end)
		busy[p] = nil
		if not done then
			warn("[WinterGift]", err)
		end
	end)
	prompt.Parent = parcel
end
return Service
