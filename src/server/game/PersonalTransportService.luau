--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Http = game:GetService("HttpService")
local Parking = require(game:GetService("ReplicatedStorage").Shared.world.PersonalParking)
local Config = require(script.Parent.PersonalTransportConfig)
local Catalog = require(script.Parent.VehicleCatalog)
local Rules = require(script.Parent.PersonalTransportRules)
local Finish = require(game.ReplicatedStorage.Shared.vehicle.CarFinish)
local Stations = require(script.Parent.GarageStations)
local Service = {}
function Service.new(context: any): any
	local profiles, vehicles, dealer = context.profiles, context.vehicles, context.dealer
	local api = {}
	local function status(player: Player, id: string, data: any): string
		local car = data.Garage.Cars[id]
		if car.Impounded then
			return "Impounded"
		end
		if car.NeedsRecovery then
			return "Recovery"
		end
		local r = vehicles.get(player, "Personal", id)
		if not r or r.car.model:GetAttribute("CatalogId") ~= id then
			return "Garage"
		end
		if r.car.seat.Occupant then
			return "Occupied"
		end
		if
			not r.car.model.Parent
			or r.car.chassis.CFrame.UpVector.Y < 0.35
			or r.needsRecovery
			or r.wasStuck
			or (r.stuckTime or 0) >= Config.StuckSeconds
		then
			return "Recovery"
		end
		return "Parked"
	end
	local function spawnAt(player: Player, id: string, frame: CFrame): (boolean, string)
		local ok, reason = dealer.flush(player)
		if not ok then
			return false, reason
		end
		local removed, message = vehicles.remove(player, "Personal", id)
		if not removed then
			return false, message
		end
		local data = profiles:get(player.UserId)
		local spawned, result = vehicles.spawn(
			player,
			"Personal",
			id,
			{ Color = data.Garage.Cars[id].Color, ParkingFrame = frame }
		)
		if spawned then
			dealer.attach(player, vehicles.get(player, "Personal", id), data)
		end
		return spawned, if spawned then L10n.source("Text.cea92fec644f") else result
	end
	function api.seize(player: Player, session: any, id: string)
		local data = profiles:get(player.UserId)
		local row = data and data.Garage.Cars[id]
		if not row or not row.Impounded then
			return
		end
		dealer.flush(player)
		vehicles.finish(player, "Personal", id)
		local frame = vehicles.findParking(player, Parking.ImpoundSlots, id)
		if frame then
			spawnAt(player, id, frame)
		end
		session.vehicleRevision = (session.vehicleRevision or 0) + 1
	end
	function api.snapshot(player: Player, session: any, data: any): any
		local rows = {}
		for _, entry in Catalog.snapshot(data.Owned) do
			if not data.Owned[entry.Id] then
				continue
			end
			local q = session.vehicleQuotes and session.vehicleQuotes[entry.Id]
			local r = vehicles.get(player, "Personal", entry.Id)
			table.insert(rows, {
				Id = entry.Id,
				Name = entry.Name,
				Status = status(player, entry.Id, data),
				Color = data.Garage.Cars[entry.Id].Color,
				Colors = entry.Colors,
				Looks = data.Garage.Cars[entry.Id].Looks or Finish.Default,
				GiftStickers = if data.PostGift
					then { River = data.PostGift.Received.River, Sun = data.PostGift.Received.Sun }
					else nil,
				PlatePrice = require(script.Parent.CarFinishRules).PlatePrice,
				Token = q and q.Token,
				Position = if r and r.car.model:GetAttribute("CatalogId") == entry.Id
					then r.car.chassis.Position
					else nil,
			})
		end
		return {
			PersonalTransport = {
				Cars = rows,
				TowPrice = Config.TowPrice,
				Impound = Parking.Impound,
				Revision = session.vehicleRevision or 0,
			},
		}
	end
	local function quotes(session: any, data: any)
		session.vehicleQuotes = {}
		for id in data.Garage.Cars do
			session.vehicleQuotes[id] = {
				Token = Http:GenerateGUID(false),
				Serial = (data.Garage.Cars[id].TowSerial or 0) + 1,
			}
		end
		session.vehicleRevision = (session.vehicleRevision or 0) + 1
	end
	function api.bindStations(sessions: any, publish: any)
		Stations.bind(function(player, marker)
			local session, data = sessions[player], profiles:get(player.UserId)
			if not session or not data or os.clock() < (session.nextGarageOpen or 0) then
				return
			end
			session.nextGarageOpen = os.clock() + 0.45
			local ok, reason = Stations.access(player, data, marker)
			if not ok then
				publish(player, reason)
				return
			end
			session.garageStation = marker
			quotes(session, data)
			publish(player, nil, "MyTransport")
		end)
	end
	function api.handle(player: Player, session: any, action: string, payload: any): string?
		if
			action ~= "OpenMyTransport"
			and action ~= "CallPersonal"
			and action ~= "TowPersonal"
			and action ~= "CollectPersonal"
			and action ~= "ChangeVehicleFinish"
		then
			return nil
		end
		local data = profiles:get(player.UserId)
		if action == "OpenMyTransport" then
			session.garageStation = nil
			if not data.Civic.Phone then
				return L10n.source("Text.9cacdd6d3ac8")
			end
			quotes(session, data)
			return L10n.source("Text.d639e242fb78")
		end
		local station = session.garageStation
		if station then
			local ok, reason = Stations.access(player, data, station)
			if not ok then
				return reason
			end
		elseif not data.Civic.Phone then
			return L10n.source("Text.9cacdd6d3ac8")
		end
		if session.refuel or session.testDrive then
			return L10n.source("Text.99eb5b34d009")
		end
		if type(payload) ~= "string" then
			return "InvalidRequest"
		end
		if action == "ChangeVehicleFinish" then
			local id, token, field, digits =
				string.match(payload, "^([%w_]+):([%x%-]+):(%a+):(%d+)$")
			local quote = id and session.vehicleQuotes and session.vehicleQuotes[id]
			local entry = id and Catalog.get(id)
			if not quote or quote.Token ~= token or not entry or not data.Owned[id] then
				return "InvalidRequest"
			end
			local ok, result = profiles:apply(player.UserId, "finish:" .. token, function(profile)
				return require(script.Parent.CarFinishRules).change(
					profile,
					id,
					field,
					tonumber(digits),
					#entry.Colors
				)
			end)
			if ok then
				quote.Token = Http:GenerateGUID(false)
				session.vehicleRevision = (session.vehicleRevision or 0) + 1
				local record = vehicles.get(player, "Personal", id)
				if record and record.car.model:GetAttribute("CatalogId") == id then
					require(script.Parent.Parent.vehicle.PersonalFinish).apply(
						record,
						entry,
						player.UserId,
						profiles:get(player.UserId).Garage.Cars[id]
					)
				end
			end
			return if ok then L10n.source("Text.9198951083b9") else result
		end
		local id, token = string.match(payload, "^([%w_]+):([%x%-]+)$")
		local q = id and session.vehicleQuotes and session.vehicleQuotes[id]
		if not id or not q or q.Token ~= token or not data.Owned[id] then
			return L10n.source("Text.d83371b98287")
		end
		local character = player.Character
		local human = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			not root
			or not root:IsA("BasePart")
			or not human
			or human.Health <= 0
			or human.SeatPart
		then
			return L10n.source("Text.80e121290265")
		end
		local live = vehicles.get(player, "Personal", id)
		if live and live.car.seat.Occupant then
			return "ExitVehicleFirst"
		end
		local state = status(player, id, data)
		if action == "CallPersonal" then
			if state == "Recovery" then
				return L10n.source("Text.02b7275f10c8")
			end
			if state == "Impounded" then
				return L10n.source("Text.535931dea1ea")
			end
			if not data.LicenseB and id ~= "moped" then
				return L10n.source("Text.845103617e60")
			end
			if live then
				local liveId = live.car.model:GetAttribute("CatalogId")
				if status(player, liveId, data) == "Recovery" then
					return L10n.source("Text.8ed4c708dc50")
				end
			end
			local candidates = if station then Stations.bays(station) else Parking.Bays
			local frame = vehicles.findParking(player, candidates, id)
			if not frame then
				return "ParkingFull"
			end
			local _, result = spawnAt(player, id, frame)
			q.Token = Http:GenerateGUID(false)
			session.vehicleRevision += 1
			return result
		elseif action == "TowPersonal" then
			if state == "Impounded" then
				return L10n.source("Text.de0c163c757c")
			end
			if state ~= "Recovery" then
				return L10n.source("Text.34d32bd3a617")
			end
			if live and live.car.model:GetAttribute("CatalogId") ~= id then
				return L10n.source("Text.ac17025b95f4")
			end
			local frame = vehicles.findParking(player, Parking.ImpoundSlots, id)
			if not frame then
				return "ParkingFull"
			end
			local saved, reason = dealer.flush(player)
			if not saved then
				return reason
			end
			local ok, message = profiles:apply(
				player.UserId,
				"tow:" .. id .. ":" .. q.Serial,
				function(p)
					return Rules.tow(p, id, q.Serial)
				end
			)
			if not ok then
				return message
			end -- unknown outcome never restores the old car
			vehicles.finish(player, "Personal", id)
			local placed = spawnAt(player, id, frame)
			session.vehicleRevision += 1
			return if placed then message else L10n.source("Text.2189dbed4ded")
		else
			if state ~= "Impounded" then
				return L10n.source("Text.006d296dac35")
			end
			if (root.Position - Parking.Impound).Magnitude > 42 then
				return L10n.source("Text.960b2f55f8df")
			end
			local frame = vehicles.findParking(player, Parking.ImpoundSlots, id)
			if not frame then
				return "ParkingFull"
			end
			local serial = data.Garage.Cars[id].TowSerial
			local ok, message = profiles:apply(
				player.UserId,
				"collect:" .. id .. ":" .. serial,
				function(p)
					return Rules.collect(p, id, serial)
				end
			)
			if not ok then
				return message
			end
			local placed = spawnAt(player, id, frame)
			if placed then
				local city = workspace:FindFirstChild("City")
				local audio = city and city:FindFirstChild("Audio")
				local gate = audio and audio:FindFirstChild("ImpoundGate", true)
				if gate then
					gate:SetAttribute("OpenedAt", workspace:GetServerTimeNow())
				end
			end
			q.Serial = serial + 1
			q.Token = Http:GenerateGUID(false)
			session.vehicleRevision += 1
			return if placed then message else L10n.source("Text.7a3a59c01e9c")
		end
	end
	function api.idle(player: Player, record: any)
		if record.car.seat.Occupant then
			return
		end
		local data = profiles:get(player.UserId)
		if not data then
			return
		end
		local id = record.car.model:GetAttribute("CatalogId")
		if status(player, id, data) == "Recovery" then
			local ok = profiles:apply(
				player.UserId,
				"recovery:" .. id .. ":" .. (data.Garage.Cars[id].TowSerial or 0),
				function(p)
					p.Garage.Cars[id].NeedsRecovery = true
					return true, "RecoverySaved"
				end
			)
			if not ok then
				return
			end
		end
		local ok = dealer.flush(player)
		if
			ok
			and vehicles.get(player, "Personal", id) == record
			and not record.car.seat.Occupant
		then
			vehicles.remove(player, "Personal", id)
		end
	end
	function api.cleanup(player: Player)
		local ids = vehicles.takeDepartureRecovery(player) or {}
		local data = profiles:get(player.UserId)
		if not data then
			return
		end
		for id in data.Garage.Cars do
			if status(player, id, data) == "Recovery" then
				ids[id] = true
			end
		end
		for id in ids do
			if data.Garage.Cars[id] then
				profiles:apply(
					player.UserId,
					"recovery:" .. id .. ":" .. (data.Garage.Cars[id].TowSerial or 0),
					function(p)
						p.Garage.Cars[id].NeedsRecovery = true
						return true, "RecoverySaved"
					end
				)
			end
		end
	end
	return api
end
return Service
