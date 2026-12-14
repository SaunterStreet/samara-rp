--!strict
-- Edit installer for road fixtures. Run once on a backed-up local place.
local Http = game:GetService("HttpService")
local Finish = {}
function Finish.install(city: Instance, palette: Instance, areas: any): any
	assert(
		not game:GetService("RunService"):IsRunning() and city == workspace.City,
		"Local Edit city required"
	)
	assert(type(areas) == "table" and #areas > 40, "Missing surveyed junction footprints")
	local roads = city.Roads
	local layer = roads:FindFirstChild("RetentionStreetDetails")
	if not layer then
		layer = Instance.new("Folder")
		layer.Name = "RetentionStreetDetails"
		layer.Parent = roads
	end
	local history = game.ServerStorage:FindFirstChild("_archive")
	assert(history, "Missing place authoring archive")
	local archive = history:FindFirstChild("BeforeRetentionStreetDetails")
	if not archive then
		archive = Instance.new("Folder")
		archive.Name = "BeforeRetentionStreetDetails"
		archive.Parent = history
	end
	local function step(name: string, apply: () -> any): any
		local receipt = layer:GetAttribute(name)
		if type(receipt) == "string" then
			return Http:JSONDecode(receipt)
		end
		local value = apply()
		layer:SetAttribute(name, Http:JSONEncode(value))
		return value
	end
	local street = require(script.Parent.BridgeAndStops)
	local marks = require(script.Parent.MarkingSurvey)
	local corners = require(script.Parent.CornerMasts)
	local stats = {}
	stats.bridge = step("Bridge", function()
		return street.bridge(city, palette, layer)
	end)
	stats.stops = step("Stops", function()
		return street.stops(city)
	end)
	stats.parking = step("Parking", function()
		return street.parking(city, archive, layer)
	end)
	stats.markings = step("Markings", function()
		return marks.install(city, areas, archive)
	end)
	stats.corners = step("Corners", function()
		return corners.install(city, layer, archive)
	end)
	return stats
end
function Finish.audit(city: Instance): any
	return require(script.Parent.StreetInspection).run(city)
end
return Finish
