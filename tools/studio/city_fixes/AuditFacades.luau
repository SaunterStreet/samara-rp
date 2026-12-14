--!strict
local Geometry = require(script.Parent.FacadeGeometry)
local Sightline = require(script.Parent.SignSightline)
local Cleanup = require(script.Parent.SignCleanup)
local Audit = {}
local function pose(parts: { MeshPart }, plate: BasePart): number?
	local normal = plate.CFrame.ZVector
	local hit = Geometry.ray(parts, plate.Position + normal * 0.4, -normal, 2.2)
	return if hit then (plate.Position - hit.position):Dot(normal) else nil
end
local function signSupported(parts: { MeshPart }, folder: Instance, plate: BasePart): boolean
	local mounting = plate:GetAttribute("ProjectionMount")
	if mounting ~= "Mechanic" and mounting ~= "Grocery" then
		return pose(parts, plate) ~= nil
	end
	for i = 1, 2 do
		local support = folder:FindFirstChild("RoofSignPost" .. i)
		if not support or not support:IsA("MeshPart") then
			return false
		end
		local foot = support:GetAttribute("RoofAnchor")
		if typeof(foot) ~= "Vector3" then
			return false
		end
		local hit = Geometry.ray(parts, foot + Vector3.yAxis, -Vector3.yAxis, 2)
		local attach =
			plate.CFrame:PointToObjectSpace(support.Position + Vector3.yAxis * support.Size.Y / 2)
		if
			not hit
			or (hit.position - foot).Magnitude > 0.10
			or math.abs(attach.X) > plate.Size.X / 2
			or math.abs(attach.Y) > plate.Size.Y / 2
			or math.abs(attach.Z) > 0.23
		then
			return false
		end
	end
	return true
end

local function checkShell(palette: Instance, lot: Model, r: any): string?
	local raw = palette.Buildings:FindFirstChild(r.new)
	if not raw or not raw:IsA("Model") then
		return "Нет исходной модели"
	end
	local anchors = {}
	for _, p in lot:GetDescendants() do
		if
			p:IsA("MeshPart")
			and not p:GetAttribute("FacadeDetail")
			and not p:FindFirstAncestor("FacadeDetails")
		then
			anchors[p.Name .. "/" .. p.MeshId] = p
		end
	end
	local scale = lot:GetScale() / raw:GetScale()
	if math.abs(scale - r.scale) > 0.002 then
		return "Масштаб отличается от расписания"
	end
	local original, copy
	for _, p in raw:GetDescendants() do
		if not p:IsA("MeshPart") then
			continue
		end
		local installed = anchors[p.Name .. "/" .. p.MeshId]
		if not installed then
			if not Cleanup.unwanted(lot, p) then
				return "Не найдена деталь источника " .. p.Name
			end
			continue
		end
		if not original then
			original, copy = p, installed
		end
		local expected = (original :: MeshPart).CFrame:ToObjectSpace(p.CFrame)
		local current = (copy :: MeshPart).CFrame:ToObjectSpace(installed.CFrame)
		local _, angle = expected.Rotation:ToObjectSpace(current.Rotation):ToAxisAngle()
		if
			(current.Position - expected.Position * scale).Magnitude > 0.13
			or math.abs(angle) > 0.004
			or (installed.Size - p.Size * scale).Magnitude > 0.16
		then
			return "Нарушен относительный трансформ " .. p.Name
		end
	end
	if not original then
		return "Нет сопоставимых деталей"
	end
	return nil
end
local function passage(city: Instance, frame: CFrame): string?
	local q = RaycastParams.new()
	q.FilterType = Enum.RaycastFilterType.Include
	q.FilterDescendantsInstances = { city }
	q.RespectCanCollide = true
	for _, offset in { -1.05, 0, 1.05 } do
		for _, y in { 1.35, 3.45, 5.7 } do
			local begin = frame:PointToWorldSpace(Vector3.new(offset, y, 1.1))
			local travel = frame.ZVector * 8
			local hit = workspace:Raycast(begin, travel, q)
				or workspace:Raycast(begin + travel, -travel, q)
			if hit then
				return hit.Instance:GetFullName()
			end
		end
	end
	return nil
end
function Audit.run(
	city: Instance,
	palette: Instance,
	schedule: any,
	zone: string?,
	triangles: boolean?
): any
	local report: any = {
		lots = 0,
		numbered = 0,
		streetPlates = 0,
		functionSigns = 0,
		portals = 0,
		replacements = 0,
		failures = {},
		evidence = {},
		runs = {},
	}
	local groups = {}
	local labels = {}
	for _, m in city.Markers.Address:GetChildren() do
		if m:IsA("BasePart") then
			labels[m:GetAttribute("Id")] = m:GetAttribute("Label")
		end
	end
	local function issue(r: any, msg: string)
		table.insert(report.failures, { r.zone, r.name, msg })
	end
	for _, r in schedule do
		if zone and zone ~= r.zone then
			continue
		end
		local lot = Geometry.lot(city, r)
		if not lot or not lot:IsA("Model") then
			issue(r, "Нет модели участка")
			continue
		end
		report.lots += 1
		local source = lot:GetAttribute("PaletteSource")
		if r.new then
			report.replacements += 1
			if source ~= r.new then
				issue(r, "Неверный донор: " .. tostring(source))
			end
			local err = checkShell(palette, lot, r)
			if err then
				issue(r, err)
			end
		end
		local group = r.road .. "/" .. r.side
		groups[group] = groups[group] or {}
		table.insert(groups[group], { r.chain, source, r.name })
		for _, p in lot:GetDescendants() do
			if
				p:IsA("MeshPart")
				and not p:GetAttribute("FacadeDetail")
				and Cleanup.unwanted(lot, p)
			then
				issue(r, "Чужая надпись " .. p.Name)
				break
			end
		end
		if not r.number and not r.title then
			continue
		end
		local folder = lot:FindFirstChild("FacadeDetails")
		if not folder then
			issue(r, "Нет оформления фасада")
			continue
		end
		local parts = if triangles then Geometry.skin(lot) else {}
		if r.number then
			local sign = folder:FindFirstChild("AddressPlate")
			if
				not sign
				or not sign:IsA("BasePart")
				or sign:GetAttribute("HouseNumber") ~= r.number
			then
				issue(r, "Не установлен номер")
			else
				report.numbered += 1
				if r.corner then
					report.streetPlates += 1
				end
				if r.address and labels[r.address] ~= r.streetName .. ", дом " .. r.number then
					issue(r, "Номер не совпадает с адресом игры")
				end
				if triangles and not pose(parts, sign) then
					issue(r, "Адресная табличка не касается фасада")
				end
			end
		end
		if r.title then
			local sign = folder:FindFirstChild("FunctionSign")
			local valid = false
			if sign and sign:IsA("BasePart") then
				for _, part in sign:GetDescendants() do
					if part:IsA("TextLabel") and part.Text == r.title then
						valid = true
						break
					end
				end
				if triangles then
					local entrance = folder:GetAttribute("WallFrame")
					local floor = if typeof(entrance) == "CFrame" then entrance.Y else 0.15
					if not Sightline.clear(parts, sign.CFrame, sign.Size, floor) then
						issue(
							r,
							"Часть букв перекрыта геометрией здания с уровня глаз"
						)
					end
				end
				if triangles and not signSupported(parts, folder, sign) then
					issue(r, "Вывеска без опоры")
				end
			end
			if valid then
				report.functionSigns += 1
			else
				issue(r, "Не найдена надпись " .. r.title)
			end
		end
		if not r.address and not (r.new and r.portal) then
			continue
		end
		report.portals += 1
		local frame = folder:GetAttribute("WallFrame")
		local marker = city.Doors:FindFirstChild("TODO_" .. r.portal .. "_Entrance")
		if typeof(frame) ~= "CFrame" or not marker or not marker:IsA("BasePart") then
			issue(r, "Маркер или фасадная привязка отсутствует")
			continue
		end
		for _, id in { "DoorLeaf", "DoorFrame", "DoorHandle", "Stoop", "Canopy", "PorchLight" } do
			local mesh = folder:FindFirstChild(id)
			if not mesh or not mesh:IsA("MeshPart") or mesh.Transparency >= 1 then
				issue(r, "Нет видимой детали " .. id)
			end
		end
		local markerLocal = frame:PointToObjectSpace(marker.Position)
		local path = lot:FindFirstChild("Подход")
		local pathGap = 100
		if path and path:IsA("BasePart") then
			local lip = frame:PointToWorldSpace(Vector3.new(0, 0.11, 2.50))
			local localLip = path.CFrame:PointToObjectSpace(lip)
			pathGap = math.sqrt(localLip.X ^ 2 + (math.abs(localLip.Z) - path.Size.Z / 2) ^ 2)
		end
		if pathGap > 0.35 then
			issue(r, "Порог не доходит до конца дорожки")
		end
		if
			math.abs(markerLocal.X) > 0.1
			or math.abs(markerLocal.Z - 0.91) > 0.15
			or marker.CFrame.LookVector:Dot(frame.ZVector) < 0.99
		then
			issue(r, "Маркер смещён от полотна")
		end
		local block = passage(city, frame)
		if block then
			issue(r, "Подход перекрыт: " .. block)
		end
		local wallGap = nil
		if triangles then
			local near = Geometry.ray(
				parts,
				frame.Position + Vector3.yAxis * 4 + frame.ZVector * 1.1,
				-frame.ZVector,
				3
			)
			wallGap = if near
				then math.abs((near.position - frame.Position):Dot(frame.ZVector))
				else 100
			if wallGap > 0.65 then
				issue(
					r,
					"Полотно без опоры ("
						.. string.format("%.2f", wallGap)
						.. " stud)"
				)
			end
		end
		table.insert(report.evidence, {
			id = r.portal,
			x = marker.Position.X,
			z = marker.Position.Z,
			pathGap = pathGap,
			wallGap = wallGap,
			clear = block == nil,
		})
	end
	for road, list in groups do
		table.sort(list, function(a, b)
			return a[1] < b[1]
		end)
		for i = 3, #list do
			if list[i][2] == list[i - 1][2] and list[i][2] == list[i - 2][2] then
				table.insert(report.runs, { road, list[i][3], list[i][2] })
			end
		end
	end
	Geometry.release()
	return report
end
return Audit
