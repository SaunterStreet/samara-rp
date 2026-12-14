--!strict
-- The closed city workshop leads to a separate room through its door prompt.
-- Its interior partition can hide whole distant residential models on this client.
local Occlusion = {}

local models = {
	["khrushchevka-small"] = true,
	In_House_Aparment_Russia = true,
	In_Post_Soviet_Modular_House = true,
	In_Soviet_Block_Apartment = true,
}
-- Compare the numeric identities of two geometry assets already on the model.
local firstId = "103001631824519"
local secondId = "98223307926569"

type Group = {
	parts: { [MeshPart]: number },
	hidden: boolean,
	bounds: { Vector3 }?,
}

local function setHidden(group: Group, hide: boolean)
	if group.hidden == hide then
		return
	end
	for part, previous in group.parts do
		if hide then
			group.parts[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
		else
			part.LocalTransparencyModifier = previous
		end
	end
	group.hidden = hide
end

local function corners(model: Model): { Vector3 }
	local frame, size = model:GetBoundingBox()
	local points = {}
	for _, x in { -0.5, 0.5 } do
		for _, y in { -0.5, 0.5 } do
			for _, z in { -0.5, 0.5 } do
				table.insert(points, frame * (size * Vector3.new(x, y, z)))
			end
		end
	end
	return points
end

function Occlusion.covers(partition: BasePart, eye: Vector3, points: { Vector3 }): boolean
	local frame = partition.CFrame
	local half = partition.Size * 0.5
	local pos = frame:PointToObjectSpace(eye)
	-- Stay away from the coplanar singularity and retain a border around the wall.
	if #points ~= 8 or pos.Z <= 0.5 then
		return false
	end
	for _, point in points do
		local corner = frame:PointToObjectSpace(point)
		if corner.Z >= -0.5 then
			return false
		end
		local t = pos.Z / (pos.Z - corner.Z)
		local intersection = pos + (corner - pos) * t
		if math.abs(intersection.X) >= half.X - 0.4 or math.abs(intersection.Y) >= half.Y - 0.4 then
			return false
		end
	end
	-- The wall and the projected box are convex; their straight edges cannot
	-- protrude when every corner lies strictly inside the opaque rectangle.
	return true
end

local function wallFrame(part: MeshPart): (CFrame, Vector3)
	-- Source FBX coordinates in metres. The two halves meet at X=0. The forward
	-- brick face is at Z=6.78 and the roof begins above Y=7.47. This partition
	-- sits 1.38 m behind the brick and ends well inside its side walls and roof.
	local scale = part.Size / Vector3.new(13.106893, 10.420704, 14.586442)
	local offset = Vector3.new(-5.017665, 3.43 - 5.21035, 5.40) * scale
	return part.CFrame * CFrame.new(offset), Vector3.new(21.0, 6.36, 0.08) * scale
end

local function attach(city: Instance): () -> ()
	local RunService = game:GetService("RunService")
	local groups: { [Model]: Group } = {}
	local owner: { [MeshPart]: Model } = {}
	local wall: Part? = nil
	local last: Vector3? = nil
	local dirty = true
	local active = false
	local connections: { RBXScriptConnection } = {}
	local function add(item: Instance)
		if not item:IsA("MeshPart") or not item.Anchored or item.Transparency >= 1 then
			return
		end
		local model = item:FindFirstAncestorOfClass("Model")
		while model and model ~= city do
			local source = model:GetAttribute("PaletteSource")
			if type(source) == "string" and (models :: { [string]: boolean })[source] then
				local group = groups[model]
				if not group then
					group = { parts = {}, hidden = false, bounds = nil }
					groups[model] = group
				end
				group.parts[item], owner[item] = item.LocalTransparencyModifier, model
				if group.hidden then
					item.LocalTransparencyModifier = 1
				end
				group.bounds, dirty = nil, true
				break
			end
			model = model:FindFirstAncestorOfClass("Model")
		end
	end
	local function remove(item: Instance)
		if not item:IsA("MeshPart") then
			return
		end
		local model = owner[item]
		local group = model and groups[model]
		if group then
			if group.hidden then
				item.LocalTransparencyModifier = group.parts[item]
			end
			group.parts[item], owner[item], group.bounds = nil, nil, nil
			if not next(group.parts) then
				groups[model] = nil
			end
			dirty = true
		end
	end
	table.insert(connections, city.DescendantAdded:Connect(add))
	table.insert(connections, city.DescendantRemoving:Connect(remove))
	for _, item in city:GetDescendants() do
		add(item)
	end
	local function source(): MeshPart?
		local center = city:FindFirstChild("Center")
		local shop = center and center:FindFirstChild("Workshop")
		local a = shop and shop:FindFirstChild("F_00_00")
		local b = shop and shop:FindFirstChild("F_00_01")
		if not a or not a:IsA("MeshPart") or not b or not b:IsA("MeshPart") then
			return nil
		end
		if
			a.MeshId:match("(%d+)$") ~= firstId
			or b.MeshId:match("(%d+)$") ~= secondId
			or not a.Anchored
			or not b.Anchored
		then
			return nil
		end
		if
			a.Transparency > 0
			or b.Transparency > 0
			or a.LocalTransparencyModifier > 0
			or b.LocalTransparencyModifier > 0
		then
			return nil
		end
		-- Check the intact, aligned pair. A replaced or split building opts out.
		local offset = a.CFrame:PointToObjectSpace(b.Position) / a.Size
		if
			(offset - Vector3.new(-0.76564, 0, 0)).Magnitude > 0.008
			or (a.Size - b.Size).Magnitude > 0.1
			or a.CFrame.LookVector:Dot(b.CFrame.LookVector) < 0.999
		then
			return nil
		end
		return a
	end
	table.insert(
		connections,
		RunService.PreRender:Connect(function()
			local camera = workspace.CurrentCamera
			local eye = camera and camera.CFrame.Position
			local a = source()
			local near = a ~= nil and eye ~= nil and (eye - a.Position).Magnitude < 135
			if not near or not eye or not a then
				if active then
					for _, group in groups do
						setHidden(group, false)
					end
					if wall then
						wall:Destroy()
					end
					wall, last, active, dirty = nil, nil, false, true
				end
				return
			end
			local frame, size = wallFrame(a)
			if not wall then
				local part = Instance.new("Part")
				part.Name, part.Anchored = "WorkshopInnerWallLocal", true
				part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow =
					false, false, false, false
				part.Color, part.Material = Color3.fromRGB(67, 62, 56), Enum.Material.Concrete
				part.CFrame, part.Size, part.Parent = frame, size, workspace
				wall, active, dirty = part, true, true
			elseif wall.CFrame ~= frame or wall.Size ~= size then
				wall.CFrame, wall.Size, dirty = frame, size, true
			end
			if not dirty and last and (last - eye).Magnitude < 0.04 then
				return
			end
			last, dirty = eye, false
			for model, group in groups do
				local points = group.bounds or corners(model)
				group.bounds = points
				setHidden(
					group,
					(model:GetPivot().Position - eye).Magnitude > 180
						and Occlusion.covers(wall :: Part, eye, points)
				)
			end
		end)
	)
	return function()
		for _, link in connections do
			link:Disconnect()
		end
		for _, group in groups do
			setHidden(group, false)
		end
		if wall then
			wall:Destroy()
		end
	end
end
function Occlusion.start(): () -> ()
	local current: Instance? = nil
	local detach: (() -> ())? = nil
	local function update()
		local city = workspace:FindFirstChild("City")
		if city == current then
			return
		end
		if detach then
			detach()
		end
		current, detach = city, if city then attach(city) else nil
	end
	local function changed(child: Instance)
		if child.Name == "City" then
			update()
		end
	end
	local added = workspace.ChildAdded:Connect(changed)
	local removed = workspace.ChildRemoved:Connect(changed)
	update()
	return function()
		added:Disconnect()
		removed:Disconnect()
		if detach then
			detach()
		end
	end
end

return table.freeze(Occlusion)
