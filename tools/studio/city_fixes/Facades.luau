--!strict
local Geometry = require(script.Parent.FacadeGeometry)
local Sightline = require(script.Parent.SignSightline)
local Fixtures = require(script.Parent.EntryFixtures)
local Clearance = require(script.Parent.EntranceClearance)
local Cleanup = require(script.Parent.SignCleanup)
local Facades = {}
local UP = Vector3.yAxis
local names = { Bus = true, Tram = true, Trolley = true, Minibus = true }
local bay = {
	Mechanic = { -4.8, 7.0, 6.8 },
	Tram = { -15, 11, 11 },
	Bus = { -16, 12, 9.8 },
	Trolley = {
		-14,
		12,
		10,
	},
}
local function basis(p: Vector3, out: Vector3): CFrame
	return CFrame.fromMatrix(p, Vector3.new(out.Z, 0, -out.X), UP, out)
end
local function height(p: Vector3, prior: number): number
	local query = RaycastParams.new()
	query.FilterType = Enum.RaycastFilterType.Include
	query.FilterDescendantsInstances = { workspace.Terrain, workspace.City.Roads }
	query.RespectCanCollide = true
	local hit = workspace:Raycast(p + UP * 35, -UP * 85, query)
	return if hit then hit.Position.Y + 0.025 else prior
end
local function atWall(parts: { MeshPart }, hint: Vector3, out: Vector3): Vector3?
	local hit = Geometry.ray(parts, hint + out * 40, -out, 130)
	if hit then
		return hit.position
	end
	return nil
end
local function updatePath(lot: Model, r: any, base: CFrame)
	local p = lot:FindFirstChild("Подход")
	if not p or not p:IsA("Part") then
		return
	end
	-- The sidewalk end is fixed. The opposite end meets the outside of the step.
	local a = Vector3.new(r.walk[1], 0, r.walk[2])
	a += UP * height(a, p.Position.Y + p.Size.Y / 2)
	local b = (base * CFrame.new(0, 0.11, 2.50)).Position
	if (b - a).Magnitude < 1.0 then
		return
	end
	p.Size = Vector3.new(p.Size.X, 0.22, (b - a).Magnitude)
	p.CFrame = CFrame.lookAt((a + b) / 2 - UP * 0.09, b - UP * 0.09)
end
local function alignMarkers(city: Instance, r: any, base: CFrame, door: BasePart)
	local outward = base.ZVector
	local where = (base * CFrame.new(0, 2.55, 0.91)).Position
	door.CFrame = CFrame.lookAt(where, where + outward)
	if names[r.portal] then
		for _, m in city.Markers.Desk:GetChildren() do
			if m:IsA("BasePart") and m:GetAttribute("Id") == r.portal then
				local p = (base * CFrame.new(6.8, 2.6, 4.1)).Position
				m.CFrame = CFrame.lookAt(p, p + outward)
			end
		end
	end
	if r.address then
		for _, m in city.Markers.Address:GetChildren() do
			if not m:IsA("BasePart") or m:GetAttribute("Id") ~= r.address then
				continue
			end
			local id = m:GetAttribute("Job")
			if id ~= "Depot" and id ~= "CarCourier" then
				continue
			end
			local target = (base * CFrame.new(1.5, 2.1, 3.7)).Position
			local curb = m:GetAttribute("ParkingPosition")
			if
				id == "CarCourier"
				and typeof(curb) == "Vector3"
				and (target - curb).Magnitude > 43
			then
				target = curb + (target - curb).Unit * 43
			end
			m.CFrame = CFrame.lookAt(target, target + outward)
		end
	end
end
-- The café and dealer have a deep projecting fascia and the trolleybus hall has
-- pilasters in front of its recessed gates. Pick the outside edge of the real skin.
local fasciaHeight = { Dealer = 10.0, Cafe = 10.0, Trolley = 13.0 }

local visibilityReview =
	{ Hall = true, Clinic = true, School = true, Minibus = true, Impound = true }
local function clearLetters(parts: { MeshPart }, sign: BasePart, floor: number)
	local best = assert(
		Sightline.fit(parts, sign, floor),
		"Не найден вид на всю вывеску " .. sign.Parent:GetFullName()
	)
	sign.CFrame = best
end

local function mount(
	palette: Instance,
	parts: { MeshPart },
	folder: Instance,
	frame: CFrame,
	id: string
)
	local fascia = fasciaHeight[id]
	if not fascia and id ~= "Mechanic" and id ~= "Grocery" then
		return
	end
	local sign = folder:FindFirstChild("FunctionSign") :: BasePart
	assert(sign, "Нет вывески у портала " .. id)
	if fascia then
		local pos = assert(
			atWall(parts, frame.Position + UP * fascia, frame.ZVector),
			"Нет внешней фасции"
		)
		sign.CFrame = basis(pos + frame.ZVector * 0.23, frame.ZVector)
		if id == "Cafe" then
			sign.Size = Vector3.new(16.8, 2.55, sign.Size.Z)
		elseif id == "Dealer" then
			sign.Size = Vector3.new(16.0, 2.75, sign.Size.Z)
		end
	else
		local z, y = 0.60, 13.6
		if id == "Grocery" then
			-- Keep the front counter's support columns below all lettering.
			if not sign:GetAttribute("CanopyEdge") then
				sign:SetAttribute("CanopyEdge", sign.CFrame)
			end
			frame = sign:GetAttribute("CanopyEdge")
			z, y = -0.50, 3.95
		end
		local feet = {}
		for i, x in { -4.25, 4.25 } do
			local top = frame:PointToWorldSpace(Vector3.new(x, y, z))
			local roof = assert(
				Geometry.ray(parts, top + UP * 4, -UP, 16),
				"Нет крыши под опорами вывески"
			)
			feet[i] = roof.position
		end
		for i, foot in feet do
			local name = "RoofSignPost" .. i
			if not folder:FindFirstChild(name) then
				local top = Vector3.new(foot.X, frame.Position.Y + y + 0.7, foot.Z)
				local bottom = foot - UP * 0.13
				local p = Fixtures.signUpright(
					palette,
					folder,
					basis((top + bottom) / 2, frame.ZVector),
					(top - bottom).Magnitude,
					name
				)
				p:SetAttribute("RoofAnchor", foot)
			end
		end
		sign.CFrame = frame * CFrame.new(0, y, z + 0.18)
		if id == "Grocery" then
			sign:SetAttribute("ProjectionMount", id)
			return
		end
		local shutter = folder:FindFirstChild("ServiceBayDoor") :: MeshPart
		assert(shutter, "Нет ворот СТО")
		local mid = -6.85
		local v = frame:PointToObjectSpace(shutter.Position)
		local hit = assert(
			atWall(parts, frame:PointToWorldSpace(Vector3.new(mid, v.Y, 0)), frame.ZVector),
			"Нет стены под воротами"
		)
		shutter.Size = Vector3.new(6.50, shutter.Size.Y, shutter.Size.Z)
		shutter.CFrame = basis(hit + frame.ZVector * 0.33, frame.ZVector)
	end
	sign:SetAttribute("ProjectionMount", id)
end

function Facades.mountSigns(city: Instance, palette: Instance, rows: any): number
	assert(
		city == workspace.City and not game:GetService("RunService"):IsRunning(),
		"Требуется Edit"
	)
	local done = 0
	for _, r in rows do
		if
			r.portal ~= "Mechanic"
			and r.portal ~= "Grocery"
			and not fasciaHeight[r.portal]
			and not visibilityReview[r.portal]
		then
			continue
		end
		local lot = assert(Geometry.lot(city, r))
		local details = assert(lot:FindFirstChild("FacadeDetails"))
		local parts = Geometry.skin(lot)
		local frame = details:GetAttribute("WallFrame")
		if visibilityReview[r.portal] then
			local sign = details:FindFirstChild("FunctionSign") :: BasePart
			clearLetters(
				parts,
				sign,
				if typeof(frame) == "CFrame" then frame.Y else height(sign.Position, 0.15)
			)
		else
			mount(palette, parts, details, frame, r.portal)
		end
		done += 1
	end
	Geometry.release()
	return done
end

local function doLot(city: Instance, palette: Instance, lot: Model, r: any, archive: Instance): any
	local folder = lot:FindFirstChild("FacadeDetails")
	if folder and folder:GetAttribute("Revision") == 1 then
		return nil
	end
	local old = folder
	folder = Instance.new("Folder")
	folder.Name = "FacadeDetails"
	local door = if r.portal
		then city.Doors:FindFirstChild("TODO_" .. r.portal .. "_Entrance")
		else nil
	local entry = r.address ~= nil or (r.new ~= nil and r.portal ~= nil)
	if r.portal then
		assert(door and door:IsA("BasePart"), "Маркер входа отсутствует")
	end
	local original = Vector3.new(r.door[1], 0, r.door[2])
	local out = Vector3.new(r.out[1], 0, r.out[2]).Unit
	local hint = if r.title and not entry then (door :: BasePart).Position else original
	local walkway = lot:FindFirstChild("Подход")
		or lot:FindFirstChild("Площадь управы")
	local floorHeight = if walkway and walkway:IsA("BasePart")
		then walkway.Position.Y + walkway.Size.Y / 2
		else height(hint, 0.2)
	hint = Vector3.new(hint.X, floorHeight, hint.Z)
	local parts = Geometry.skin(lot)
	local frame = basis(hint, out)
	local report: any =
		{ lot = lot.Name, source = lot:GetAttribute("PaletteSource"), id = r.portal, no = r.number }
	if entry then
		local surface = assert(
			Geometry.wall(parts, hint, out, true),
			"В пределах участка нет плоскости фасада"
		)
		local n = surface.normal * Vector3.new(1, 0, 1)
		if n.Magnitude > 0.01 and n.Unit:Dot(out) > 0.88 then
			out = n.Unit
		end
		local wall = surface.wall
		wall = Vector3.new(wall.X, height(wall, floorHeight), wall.Z)
		frame = basis(wall, out)
		local leaf = Fixtures.porch(palette, folder, frame, r.tone)
		leaf.CanCollide, leaf.CanQuery = true, true
		folder:SetAttribute("WallMeshId", surface.mesh.MeshId)
		folder:SetAttribute("WallPart", surface.mesh.Name)
		folder:SetAttribute("PortalId", r.portal)
		folder:SetAttribute("WallFrame", frame)
		report.spread = surface.spread
		report.support = surface.mesh.Name
		local dimensions = bay[r.portal]
		if dimensions then
			local h = dimensions[3]
			local right = frame.RightVector
			local raw = frame.Position + right * dimensions[1] + UP * (h / 2 + 0.25)
			local panel = atWall(parts, raw, out)
			if panel then
				Fixtures.shutter(palette, folder, basis(panel + out * 0.32, out), dimensions[2], h)
			end
		end
	end
	if r.title then
		local width = math.clamp((utf8.len(r.title) or 12) * 1.07 + 3, 11, 25)
		local pos = nil
		local best = math.huge
		local signHeight = 3.15
		for _, y in { 10.7, 12.5, 9.1, 15.3, 18.0, 7.0, 5.2 } do
			for _, x in { 0, -9, 9, -16, 16, -24, 24 } do
				if entry and y < 8.5 and math.abs(x) < 11 then
					continue
				end
				local point = frame.Position + UP * y + frame.RightVector * x
				local hit = atWall(parts, point, out)
				if not hit then
					continue
				end
				local delta = (hit - point).Magnitude
				local cost = delta * 0.50 + math.abs(x) * 0.09 + math.abs(y - 10.7) * 0.56
				if cost < best then
					pos = hit
					best = cost
					signHeight = if y < 8 then 2.35 else 3.15
				end
				if cost < 0.5 then
					break
				end
			end
			if best < 0.5 then
				break
			end
		end
		assert(pos, "Нет фасада под функциональную вывеску")
		if signHeight < 3 then
			width = math.min(width, 12)
		end
		Fixtures.sign(
			folder,
			"FunctionSign",
			basis((pos :: Vector3) + out * 0.14, out),
			width,
			signHeight,
			r.title,
			r.sub,
			r.portal
		)
		if entry or r.portal == "Grocery" then
			mount(palette, parts, folder, frame, r.portal)
		end
		if visibilityReview[r.portal] then
			clearLetters(parts, folder:FindFirstChild("FunctionSign") :: BasePart, frame.Y)
		end
		report.sign = r.title
	end
	if r.number then
		local signWidth = if r.corner then 7.9 else 1.9
		local view = frame.Position + UP * 5.9
		local side1 = if r.tone % 2 == 0 then 1 else -1
		local offset = if entry then 3.1 + signWidth / 2 else math.min(r.width * 0.22, 11)
		local where = nil
		for _, shift in { side1 * offset, -side1 * offset, side1 * (offset + 3), 0 } do
			local try = atWall(parts, view + frame.RightVector * shift, out)
			if
				try
				and (try - (view + frame.RightVector * shift)).Magnitude
					< math.max(r.depth * 0.72, 15)
			then
				where = try
				break
			end
		end
		assert(where, "Нет стены для адресной таблички")
		local plate = Fixtures.sign(
			folder,
			"AddressPlate",
			basis((where :: Vector3) + out * 0.15, out),
			signWidth,
			if r.corner then 2.1 else 1.55,
			if r.corner then r.streetName else tostring(r.number),
			if r.corner then "дом " .. r.number else nil,
			nil
		)
		plate:SetAttribute("StreetName", r.streetName)
		plate:SetAttribute("HouseNumber", r.number)
		if r.address then
			plate:SetAttribute("AddressId", r.address)
		end
	end
	if entry then
		-- Commit changes to the previous working entrance only after all artwork was staged.
		report.cut = Clearance.open(lot, frame, archive)
		updatePath(lot, r, frame)
		if r.portal == "Cafe" then
			report.cut += Clearance.walkway(lot, frame, archive)
		end
		alignMarkers(city, r, frame, door :: BasePart)
	end
	if old then
		Cleanup.put(old, archive)
	end
	folder:SetAttribute("Revision", 1)
	folder.Parent = lot
	return report
end

-- Apply by district or by portal/number phase. Return every unsolved parcel for native review.
function Facades.apply(
	city: Instance,
	palette: Instance,
	schedule: any,
	zone: string?,
	phase: string?
): any
	assert(
		city == workspace.City and not game:GetService("RunService"):IsRunning(),
		"Требуется Workspace.City в Edit"
	)
	local archive = Cleanup.archive()
	local stats = { done = {}, errors = {} }
	for _, r in schedule do
		if r.zone == "Center" or (zone and zone ~= r.zone) or (not r.portal and not r.number) then
			continue
		end
		if phase == "doors" and not r.portal or phase == "numbers" and r.portal then
			continue
		end
		local lot = Geometry.lot(city, r)
		if not lot or not lot:IsA("Model") then
			table.insert(stats.errors, { r.name, "Нет корпуса" })
			continue
		end
		local ok, result = pcall(doLot, city, palette, lot, r, archive)
		if not ok then
			table.insert(stats.errors, { r.name, tostring(result) })
		elseif result then
			table.insert(stats.done, result)
		end
	end
	Geometry.release()
	return stats
end
return Facades
