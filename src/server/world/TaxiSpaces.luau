--!strict

local Shared = game:GetService("ReplicatedStorage").Shared.world
local Layout = require(Shared.ProductionLayout)
local Routes = require(Shared.TransitRoutes)
local Spaces = {}

function Spaces.configure(parent: Model): any
	local riders = Instance.new("Folder")
	riders.Name, riders.Parent = "TaxiRiders", parent
	local raw = Layout.JobHubs.Taxi.Position
	local destinations, pickups = {}, {}
	for _, stop in Layout.Stops do
		if stop.Route == "Bus" then
			local platform = Vector3.new(stop.Position[1], 1, stop.Position[3])
			local road = Vector3.new(stop.RoutePosition[1], 1, stop.RoutePosition[3])
			-- Curbside, between the road centre and the existing platform. Never
			-- require a driver to park inside a shelter or on a footpath.
			local position = road:Lerp(platform, 0.5)
			table.insert(destinations, { Id = stop.Id, Title = stop.Name, Position = position })
			if #pickups < 8 then
				table.insert(pickups, position)
			end
		end
	end
	return {
		Hub = Vector3.new(raw[1], raw[2], raw[3]),
		Destinations = destinations,
		NpcPickups = pickups,
		Route = Routes.drivingPath,
		RiderParent = riders,
	}
end

return Spaces
