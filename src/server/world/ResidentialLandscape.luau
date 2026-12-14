--!strict

-- Original exterior dressing only; buildings remain ClosedScenery.
local Layout = require(script.Parent.ResidentialLandscapeLayout)
local Meshes = require(script.Parent.MeshLibrary)
local Landscape = {}
local ASSETS = { Tree = "LindenTree", Bush = "BushCluster", Bench = "CourtyardSet" }
local LIMITS =
	{ Tree = 56, Bush = 56, Bench = 14, MeshParts = 210, Triangles = 89600, Descendants = 700 }

local function frame(item: any): CFrame
	return CFrame.new(item.At[1], item.At[2], item.At[3]) * CFrame.Angles(0, math.rad(item.Yaw), 0)
end

function Landscape.create(parent: Model, buildings: Model): Model
	assert(
		not parent:FindFirstChild("ResidentialLandscape"),
		"ResidentialLandscape already created"
	)
	assert(#Layout.Parcels == 28, "Expected28 authored residential exteriors")
	local parcels: { [string]: any } = {}
	for _, parcel in Layout.Parcels do
		local existing = buildings:FindFirstChild(parcel.Id)
		assert(
			existing
				and existing:GetAttribute("Usage") == "Residential"
				and existing:GetAttribute("ClosedScenery") == true,
			"Only existing closed residential parcels may be dressed: " .. parcel.Id
		)
		assert(not parcels[parcel.Id], "Duplicate residential parcel")
		parcels[parcel.Id] = parcel
	end
	Meshes.prepareAll({ "LindenTree", "BushCluster", "CourtyardSet" })
	local cost: any =
		{ Tree = 0, Bush = 0, Bench = 0, MeshParts = 0, Triangles = 0, Descendants = 29 }
	local seen: { [string]: boolean } = {}
	for _, item in Layout.Items do
		assert(not seen[item.Id], "Duplicate authored landscape ID")
		seen[item.Id] = true
		assert(item.Parcel == "Shared" or parcels[item.Parcel], "Unknown landscape parcel")
		if ASSETS[item.Kind] then
			cost[item.Kind] += 1
			local chunks = Meshes.prepare(ASSETS[item.Kind])
			cost.MeshParts += #chunks
			for _, chunk in chunks do
				cost.Triangles += chunk.part:GetAttribute("Triangles")
			end
			cost.Descendants += 1 + #chunks + (if item.Kind == "Tree"
				then 1
				elseif item.Kind == "Bench" then 4
				else 0)
		else
			assert(item.Kind == "Paving" or item.Kind == "Soil", "Unknown landscape element")
			cost.Descendants += 1
		end
	end
	for key, limit in LIMITS do
		assert(cost[key] <= limit, "Residential landscape exceeds " .. key .. " budget")
	end

	local model = Instance.new("Model")
	model.Name, model.Parent = "ResidentialLandscape", parent
	model:SetAttribute("AuthoringVersion", Layout.Version)
	model:SetAttribute("ClosedSceneryOnly", true)
	local groups: { [string]: Model } = {}
	for _, parcel in Layout.Parcels do
		local group = Instance.new("Model")
		group.Name, group.Parent = parcel.Id, model
		group:SetAttribute("LandscapeTheme", parcel.Theme)
		groups[parcel.Id] = group
	end
	local function block(
		into: Instance,
		name: string,
		size: Vector3,
		pose: CFrame,
		material: Enum.Material,
		color: Color3,
		collide: boolean
	): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Material, p.Color = name, size, pose, material, color
		p.Anchored, p.CanTouch, p.CanCollide, p.CanQuery = true, false, collide, collide
		p.TopSurface, p.BottomSurface, p.Parent =
			Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, into
		return p
	end
	local function proxy(into: Instance, name: string, size: Vector3, pose: CFrame): Part
		local p =
			block(into, name, size, pose, Enum.Material.Wood, Color3.fromRGB(105, 92, 72), true)
		p.Transparency = 1
		p:SetAttribute("CollisionProxy", true)
		return p
	end
	for index, item in Layout.Items do
		local into = groups[item.Parcel] or model
		local pose = frame(item)
		if item.Kind == "Paving" or item.Kind == "Soil" then
			local modern = parcels[item.Parcel] and parcels[item.Parcel].Theme == "ModernFrontage"
			local color = if item.Kind == "Soil"
				then Color3.fromRGB(113, 105, 81)
				elseif modern then Color3.fromRGB(173, 178, 170)
				else Color3.fromRGB(181, 175, 153)
			block(
				into,
				item.Id,
				Vector3.new(item.Size[1], item.Size[2], item.Size[3]),
				pose,
				if item.Kind == "Soil" then Enum.Material.Ground else Enum.Material.Pavement,
				color,
				item.Kind == "Paving"
			)
		else
			local visual = Meshes.place(ASSETS[item.Kind], into, pose, item.Scale)
			visual.Name = item.Id
			if item.Kind == "Tree" then
				-- A small tilted cylinder stays inside the visible original trunk.
				local trunk = proxy(
					visual,
					"VisibleTreeTrunk",
					Vector3.new(4.2, 0.7, 0.7) * item.Scale,
					pose
						* CFrame.new(0.063 * item.Scale, 2.1 * item.Scale, 0)
						* CFrame.Angles(0, 0, math.pi / 2 - math.atan(0.03))
				)
				trunk.Shape = Enum.PartType.Cylinder
			elseif item.Kind == "Bench" then
				assert(item.Scale == 0.8, "Precise existing slat proxies require scale.8")
				proxy(
					visual,
					"BenchSeatSlats",
					Vector3.new(6.72, 0.128, 1.632),
					pose * CFrame.new(0, 1.296, 0.008)
				)
				proxy(
					visual,
					"BenchBackSlats",
					Vector3.new(6.72, 0.896, 0.112),
					pose * CFrame.new(0, 2.08, -0.984)
				)
				for _, side in { -1, 1 } do
					local seat = Instance.new("Seat")
					seat.Name, seat.Size = "GardenSeat", Vector3.new(1.8, 0.16, 1.3)
					seat.CFrame = pose
						* CFrame.new(side * 1.7, 1.4, 0.008)
						* CFrame.Angles(0, math.pi, 0)
					seat.Anchored, seat.Transparency, seat.CanCollide, seat.CanQuery, seat.CanTouch =
						true, 1, false, false, true
					seat:SetAttribute("FurnitureSeat", true)
					seat.Parent = visual
				end
			end
		end
		if index % 25 == 0 then
			task.wait()
		end
	end
	local descendants, meshparts, triangles = model:GetDescendants(), 0, 0
	for _, item in descendants do
		if item:IsA("MeshPart") then
			meshparts += 1
			triangles += item:GetAttribute("Triangles")
		end
	end
	assert(
		#descendants + 1 == cost.Descendants and #descendants + 1 <= LIMITS.Descendants,
		"Unexpected placed landscape descendants"
	)
	assert(
		meshparts == cost.MeshParts and triangles == cost.Triangles,
		"Placed landscape differs from prepared asset cost"
	)
	model:SetAttribute("ResidentialParcels", 28)
	model:SetAttribute("PlacedDescendantsIncludingRoot", #descendants + 1)
	model:SetAttribute("PlacedMeshParts", meshparts)
	model:SetAttribute("KnownPlacedTriangles", triangles)
	return model
end

return Landscape
