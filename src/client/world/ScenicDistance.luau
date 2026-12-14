--!strict
-- A four-piece silhouette of a posed, decorative resident below two screen
-- pixels. The original face, wardrobe and pose return together on approach.
local Collection = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ScenicDistance = {}
local tag = "SamaraScenicResident"
local decorative = { Bench = true, Reader = true, Shopper = true, Sweeper = true }
type Display = { folder: Folder, parts: { [BasePart]: number }, decals: { [Decal]: number } }
local function restore(d: Display)
	for part, previous in d.parts do
		part.LocalTransparencyModifier = previous
	end
	for decal, previous in d.decals do
		decal.Transparency = previous
	end
	d.folder:Destroy()
end
local function silhouette(m: Model, root: BasePart, container: Folder): Display?
	if
		m:FindFirstChildOfClass("Humanoid")
		or Players:GetPlayerFromCharacter(m)
		or m:FindFirstChildWhichIsA("ProximityPrompt", true)
		or m:FindFirstChildWhichIsA("ClickDetector", true)
	then
		return nil
	end
	local parts, decals = {}, {}
	local groups = {
		{ "Head" },
		{ "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm" },
		{ "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" },
		{ "RightUpperLeg", "RightLowerLeg", "RightFoot" },
	}
	local pieces = {}
	for i, group in groups do
		local lo, hi = Vector3.one * 1e6, -Vector3.one * 1e6
		local main = m:FindFirstChild(group[1])
		if not main or not main:IsA("BasePart") then
			return nil
		end
		for _, name in group do
			local p = m:FindFirstChild(name)
			if not p or not p:IsA("BasePart") then
				return nil
			end
			local cf = root.CFrame:ToObjectSpace(p.CFrame)
			local h = p.Size * 0.5
			local extent = cf.RightVector:Abs() * h.X
				+ cf.UpVector:Abs() * h.Y
				+ cf.LookVector:Abs() * h.Z
			lo = lo:Min(cf.Position - extent)
			hi = hi:Max(cf.Position + extent)
		end
		pieces[i] = {
			name = group[1],
			cf = root.CFrame * CFrame.new((lo + hi) * 0.5),
			size = hi - lo,
			color = main.Color,
		}
	end
	local folder = Instance.new("Folder")
	folder.Name = "ResidentSilhouette_" .. m.Name
	for i, data in pieces do
		local p = Instance.new("Part")
		p.Name = data.name
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow =
			true, false, false, false, false
		p.CFrame, p.Size, p.Color, p.Material =
			data.cf, data.size, data.color, Enum.Material.SmoothPlastic
		if i == 1 then
			p.Shape = Enum.PartType.Ball
		end
		p.Parent = folder
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			parts[p] = p.LocalTransparencyModifier
			p.LocalTransparencyModifier = 1
		elseif p:IsA("Decal") then
			decals[p] = p.Transparency
			p.Transparency = 1
		end
	end
	folder.Parent = container
	return { folder = folder, parts = parts, decals = decals }
end
function ScenicDistance.new(container: Folder, invalidate: () -> ())
	local displays: { [Model]: Display } = {}
	local registrations: { [Model]: { root: BasePart, height: number } } = {}
	local function add(v: Instance)
		if
			not v:IsA("Model")
			or not decorative[v:GetAttribute("SceneRole")]
			or v:GetAttribute("ScenePose") ~= 2
		then
			return
		end
		local branch = v.Parent
		if
			not branch
			or branch.Name ~= "Residents"
			or not branch.Parent
			or branch.Parent.Name ~= "NeighborhoodDetails"
		then
			return
		end
		local root = v:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and root.Anchored then
			local cf, size = v:GetBoundingBox()
			local height = math.abs(cf.RightVector.Y) * size.X
				+ math.abs(cf.UpVector.Y) * size.Y
				+ math.abs(cf.LookVector.Y) * size.Z
			registrations[v] = { root = root, height = height }
			invalidate()
		end
	end
	local function remove(v: Instance)
		if not v:IsA("Model") then
			return
		end
		local d = displays[v]
		if d then
			restore(d)
			displays[v] = nil
		end
		registrations[v] = nil
	end
	local added = Collection:GetInstanceAddedSignal(tag):Connect(add)
	local removed = Collection:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, m in Collection:GetTagged(tag) do
		add(m)
	end
	local function update(at: Vector3, focalLength: number, touch: boolean)
		for m, member in registrations do
			local root = member.root
			local active = displays[m]
			local distance = (root.Position - at).Magnitude
			local pixels = member.height * focalLength / math.max(distance, 1)
			if active then
				if not touch or distance < 500 or pixels > 2.7 then
					restore(active)
					displays[m] = nil
				end
			elseif touch and distance > 600 and pixels < 2 then
				displays[m] = silhouette(m, root, container)
			end
		end
	end
	return {
		update = update,
		destroy = function()
			added:Disconnect()
			removed:Disconnect()
			for _, d in displays do
				restore(d)
			end
		end,
	}
end
return table.freeze(ScenicDistance)
