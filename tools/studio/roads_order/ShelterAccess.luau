--!strict
-- Edit after TransitWorld and RoadOrder. Fit the existing Деловой квартал shelter to its working bus stop.
local ShelterAccess = {}
local V = Vector3.new
local center = V(475.255189, 0, 163.117570)
local signAt = V(485.88, 0, 162.82)
local timetableAt = V(464.70, 0, 159.00)
local scale = 0.64
local furniture: { [string]: boolean } = {
	ShelterPost = true,
	Canopy = true,
	Bench = true,
	Backrest = true,
	BenchLeg = true,
}

-- Difference of the roof footprint (+0.12 stud) and the union of the surveyed
-- sidewalk and asphalt polygons. The remaining triangle is 3.201 square studs.
local function foundation(parent: Instance, top: number, source: BasePart)
	local y = top - 0.22
	local a, b, c =
		V(469.185225, y, 163.830650), V(472.478679, y, 166.183870), V(468.885015, y, 165.560032)
	local axis = (b - a).Unit
	local foot = a + axis * (c - a):Dot(axis)
	local rise = c - foot
	for _, endPoint in { a, b } do
		local leg = endPoint - foot
		local wedge = Instance.new("WedgePart")
		local ly, lz = rise.Unit, -leg.Unit
		wedge.Name, wedge.Anchored, wedge.CanTouch = "PavingInfill", true, false
		wedge.CFrame = CFrame.fromMatrix(foot + (rise + leg) / 2, ly:Cross(lz), ly, lz)
		wedge.Size, wedge.Material, wedge.Color =
			V(0.44, rise.Magnitude, leg.Magnitude), source.Material, source.Color
		wedge.MaterialVariant = source.MaterialVariant
		wedge.Parent = parent
	end
end

local function seatTimetable(station: Instance, y: number)
	local pole = station:FindFirstChild("TimetablePost")
	local board = station:FindFirstChild("Timetable")
	assert(
		pole and pole:IsA("BasePart") and board and board:IsA("BasePart"),
		"Не хватает стойки расписания"
	)
	local shift = timetableAt + V(0, y + pole.Size.Y / 2, 0) - pole.Position
	pole.CFrame += shift
	board.CFrame += shift
end

function ShelterAccess.install(city: Instance): any
	assert(not game:GetService("RunService"):IsRunning(), "Только в Edit")
	local v3 = city.Roads.CityV3
	local group = v3.Shelters
	local existing = group:FindFirstChild("BusShelter_3")
	local station = city.TransitNetwork.Stops.R_481_143
	local sign = city.Roads.OrderEquipment.Signs:FindFirstChild("StopBus_492")
	assert(
		existing and existing:IsA("Model") and sign and sign:IsA("Model"),
		"Требуются городской павильон и знак Делового квартала"
	)
	local ray = RaycastParams.new()
	ray.FilterType, ray.FilterDescendantsInstances =
		Enum.RaycastFilterType.Include, { v3.Sidewalk, v3.EnvironmentSurfaces }
	local function paving(at: Vector3): RaycastResult
		return assert(
			workspace:Raycast(at + V(0, 25, 0), V(0, -45, 0), ray),
			"Не найден тротуар у остановки"
		)
	end
	local ground, timeGround, signGround = paving(center), paving(timetableAt), paving(signAt)
	local bin, lid = station.LitterBin, station.BinLid
	local binGround = paving(bin.Position)
	local archive = game:GetService("ServerStorage")._archive
	local old = archive:FindFirstChild("BeforeTanneryShelter")
	if not old then
		old = Instance.new("Folder")
		old.Name, old.Parent = "BeforeTanneryShelter", archive
	end
	assert(old)
	local placed = existing:GetAttribute("FitsTanneryStop") == true
	if not placed then
		local fit = existing:Clone()
		fit:ScaleTo(existing:GetScale() * scale)
		local cf, size = fit:GetBoundingBox()
		local pose = CFrame.new(center + V(0, ground.Position.Y + size.Y / 2, 0)) * cf.Rotation
		fit:PivotTo(pose * cf:ToObjectSpace(fit:GetPivot()))
		fit:SetAttribute("FitsTanneryStop", true)
		existing.Parent = old
		fit.Parent = group
	end
	if not station:FindFirstChild("PavingInfill") then
		foundation(station, ground.Position.Y, ground.Instance)
	end
	local count = 0
	for _, part in station:GetChildren() do
		if furniture[part.Name] then
			count += 1
			part.Parent = old
		end
	end
	seatTimetable(station, timeGround.Position.Y)
	local settle = V(0, binGround.Position.Y - bin.Position.Y + bin.Size.Y / 2, 0)
	bin.CFrame += settle
	lid.CFrame += settle
	if sign:GetAttribute("PreviousBusStopFrame") == nil then
		sign:SetAttribute("PreviousBusStopFrame", sign:GetPivot())
	end
	local oldBox, size = sign:GetBoundingBox()
	local newBox = CFrame.new(signAt + V(0, signGround.Position.Y + size.Y / 2, 0))
		* oldBox.Rotation
	sign:PivotTo(newBox * oldBox:ToObjectSpace(sign:GetPivot()))
	return {
		updated = not placed,
		furnitureArchived = count,
		platform = station.Name,
		floor = ground.Position.Y,
	}
end
return ShelterAccess
