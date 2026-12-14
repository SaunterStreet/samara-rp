--!strict
local Http = game:GetService("HttpService")
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Rules = require(script.Parent.PhotoRules)
local Scene = require(script.Parent.PhotoScene)
local Board = require(script.Parent.Parent.world.PhotoBoard)
local function unpackFrame(record: any): any?
	if not record.Scene then
		return record
	end
	local ok, f = pcall(Http.JSONDecode, Http, record.Scene)
	if
		ok
		and Rules.frame(f)
		and f.Id == record.Id
		and f.Zone == record.Zone
		and f.When == record.When
	then
		return f
	end
	return nil
end
local Service = {}
function Service.start(_city: any, profiles: any)
	local city = workspace:FindFirstChild("City")
	local display = if city then Board.install(city) else nil
	local remote = Instance.new("RemoteFunction")
	remote.Name = "CityPhotos"
	local notice = Instance.new("RemoteEvent")
	notice.Name = "CityPhotoBoardEvent"
	local board = Rules.board()
	local last: { [Player]: any } = {}
	local poses: { [Player]: any } = {}
	local function near(p: Player, distance: number): boolean
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		return display ~= nil
			and display.Parent ~= nil
			and root ~= nil
			and root:IsA("BasePart")
			and p:GetAttribute("InteriorId") == nil
			and (root.Position - display.Position).Magnitude <= distance
	end
	local function revision()
		if display then
			display:SetAttribute("PhotoRevision", (display:GetAttribute("PhotoRevision") or 0) + 1)
		end
	end
	local function summary(f: any, row: any?, uid: number)
		return {
			Id = f.Id,
			When = f.When,
			Zone = f.Zone,
			Spot = f.Spot,
			People = f.People or #f.Actors,
			Light = f.Light,
			Location = f.Location,
			Likes = if row then row.Likes else 0,
			Liked = if row then row.Voters[uid] == true else false,
			Posted = row ~= nil,
			Own = row and row.Owner == uid,
		}
	end
	local prompt = display and display:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Triggered:Connect(function(p)
			if near(p, 16) then
				notice:FireClient(p)
			end
		end)
	end
	local rates = {
		Capture = 1.5,
		Album = 0.25,
		Board = 0.25,
		Detail = 0.13,
		Featured = 1.5,
		Like = 0.3,
		Post = 0.3,
		Remove = 0.4,
		Pose = 0.2,
	}
	remote.OnServerInvoke = function(p: Player, action: any, key: any, camera: any, filter: any)
		if type(action) ~= "string" or not rates[action] then
			return false, "Unavailable"
		end
		local t = os.clock()
		local limits = last[p] or {}
		last[p] = limits
		if limits[action] and t - limits[action] < rates[action] then
			return false, "Wait"
		end
		limits[action] = t
		local uid, now = p.UserId, os.time()
		local day = board.Day
		Rules.today(board, now)
		if day ~= board.Day then
			revision()
		end
		if action == "Pose" then
			if not table.find({ 1, 2, 3, 4 }, key) then
				return false, "Unavailable"
			end
			poses[p] = { index = key, untilTime = t + 8 }
			return true, key
		elseif action == "Board" or action == "Featured" then
			if not near(p, if action == "Featured" then 90 else 18) then
				return false, "Far"
			end
			local rows = Rules.ranked(board, now)
			if action == "Featured" then
				return true, if rows[1] then rows[1].Frame else nil
			end
			local cards = {}
			for _, row in rows do
				table.insert(cards, summary(row.Frame, row, uid))
			end
			return true, cards
		elseif action == "Like" then
			if not near(p, 18) then
				return false, "Far"
			end
			if not Rules.id(key) then
				return false, "Unavailable"
			end
			local row = board.Rows[key]
			local before = if row then row.Likes else 0
			local ok, reason = Rules.like(board, uid, key, now)
			if ok and row.Likes ~= before then
				revision()
			end
			return ok, reason
		end
		local data = profiles:get(uid)
		if not data then
			return false, "Unavailable"
		end
		local album = data.Photos or Rules.new()
		if action == "Album" then
			local cards = {}
			for _, f in album.Frames do
				table.insert(cards, summary(f, board.Rows[f.Id], uid))
			end
			return true, cards
		end
		if not Rules.id(key) then
			return false, "Unavailable"
		end
		local own = Rules.find(album, key)
		if action == "Capture" then
			if own or (data.Operations and data.Operations["photo:" .. key]) then
				return true, "Saved"
			end
			if #album.Frames >= Rules.MaxFrames then
				return false, "Full"
			end
			local frameId = Http:GenerateGUID(false)
			local f, why = Scene.capture(p, frameId, camera, filter, poses)
			if not f then
				return false, why
			end
			if not Rules.frame(f) then
				return false, "Unavailable"
			end
			local packed = {
				Id = f.Id,
				When = f.When,
				Zone = f.Zone,
				Spot = f.Spot,
				Location = f.Location,
				Light = f.Light,
				People = #f.Actors,
				Scene = Http:JSONEncode(f),
			}
			local ok, message = profiles:apply(uid, "photo:" .. key, function(d)
				d.Photos = d.Photos or Rules.new()
				return Rules.add(d.Photos, packed)
			end)
			return ok, if ok then "Saved" elseif message == "Full" then "Full" else "Unavailable"
		elseif action == "Detail" then
			if own then
				local frame = unpackFrame(own)
				return frame ~= nil, frame or "Unavailable"
			end
			local row = board.Rows[key]
			if row and near(p, 18) then
				return true, row.Frame
			end
		elseif own and action == "Post" then
			local was = board.Rows[key]
			local f = unpackFrame(own)
			if not f then
				return false, "Unavailable"
			end
			local ok, reason = Rules.submit(board, uid, f, now)
			if ok and not was then
				revision()
			end
			return ok, reason
		elseif own and action == "Remove" then
			local ok = profiles:apply(uid, "photo-remove:" .. key, function(d)
				local _, index = Rules.find(d.Photos, key)
				if index then
					table.remove(d.Photos.Frames, index)
				end
				return true, "RemoveDone"
			end)
			if ok and board.Rows[key] and board.Rows[key].Owner == uid then
				board.Rows[key] = nil
				revision()
			end
			return ok, if ok then "RemoveDone" else "Unavailable"
		end
		return false, "Unavailable"
	end
	Players.PlayerRemoving:Connect(function(p)
		last[p], poses[p] = nil, nil
	end)
	notice.Parent, remote.Parent = Replicated, Replicated
end
return Service
