--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local World = game:GetService("ReplicatedStorage").Shared.world
local Graph = require(World.NavigationGraph)
local Roads = require(World.RoadData)
local Theme = require(script.Parent.Parent.ui.Theme)
local Navigation = {}
local drivingGraph: any = nil
local walkingGraph: any = nil
function Navigation.new(): any
	if not drivingGraph then
		drivingGraph = Graph.new(Roads.ActiveRoads, false)
		walkingGraph = Graph.new(Roads.ActiveRoads, true)
	end
	local model = Instance.new("Folder")
	model.Name, model.Parent = "LocalGPS", workspace
	local pool: { Part } = {}
	local function segment(index: number): Part
		if pool[index] then
			return pool[index]
		end
		local p = Instance.new("Part")
		p.Name = "RouteSegment"
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow =
			true, false, false, false, false
		p.Material, p.Color = Enum.Material.Neon, Theme.Colors.Accent
		p.Parent = model
		pool[index] = p
		return p
	end
	local current = { Points = {}, Centerline = {}, Hint = "", Distance = 0, Mode = "None" }
	local nav = {}
	function nav.update(
		root: BasePart?,
		target: Vector3?,
		driving: boolean,
		course: { Vector3 }?
	): any
		local points = {}
		local hint = ""
		local direct = 0
		local mode = "None"
		local centerline = {}
		if root and target then
			direct = (target - root.Position).Magnitude
			local from, to =
				Vector2.new(root.Position.X, root.Position.Z), Vector2.new(target.X, target.Z)
			local route = (if driving then drivingGraph else walkingGraph).route(from, to)
			if driving and course then
				mode = "Drive"
				points = { from }
				for _, p in course do
					table.insert(points, Vector2.new(p.X, p.Z))
				end
				centerline = points
				hint = if #course > 0
					then L10n.text("Text.9db2c48ccd99")
					else L10n.text("Text.7f29b931f0d1")
			elseif driving and route then
				mode = "Drive"
				points = route.Points
				centerline = route.Centerline
				local meters, turn = Graph.guidance(route)
				hint = L10n.text("Text.93c994f71479")
					.. tostring(math.max(1, math.floor(meters * 0.28 + 0.5)))
					.. L10n.text("Text.753e5689eeb3")
					.. turn
				if
					direct < 70
					or route.EndDistance > 22
						and #route.Points > 0
						and (from - route.Points[#route.Points]).Magnitude < 35
				then
					hint = L10n.text("Text.f7a8818e4535")
				end
				if route.StartDistance > 45 then
					hint = L10n.text("Text.b25d5347eb24")
				end
			elseif not driving and route then
				mode = "Walk"
				points = { from }
				for _, p in route.Points do
					table.insert(points, p)
				end
				table.insert(points, to)
				centerline = points
				hint = L10n.text("Text.94abf4457ade")
			else
				mode = if driving then "Unavailable" else "Arrow"
				centerline = { from, to }
				hint = if driving
					then L10n.text("Text.ae102993fd14")
					else L10n.text("Text.b1b9c791930b")
			end
			if not driving then
				local delta = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
				local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
				local turn = L10n.text("Text.2ee360ce6772")
				if delta.Magnitude > 1 and look.Magnitude > 0.1 then
					local dot = look.Unit:Dot(delta.Unit)
					local side = look.Unit:Cross(delta.Unit).Y
					turn = if dot < -0.6
						then L10n.text("Text.4f638514804e")
						elseif dot > 0.75 then L10n.text("Text.2ee360ce6772")
						elseif side < 0 then L10n.text("Text.61ff13331cab")
						else L10n.text("Text.52412c38fb39")
				end
				hint = L10n.text("Text.68801481bd56")
					.. turn
					.. ", "
					.. tostring(math.max(1, math.round(direct * 0.28)))
					.. L10n.text("Text.bf2cef53b558")
			end
		end
		local used = 0
		for i = 2, #points do
			if used >= 80 then
				break
			end
			local a, b = points[i - 1], points[i]
			local length = (b - a).Magnitude
			if length < 0.1 then
				continue
			end
			used += 1
			local p = segment(used)
			local av, bv = Vector3.new(a.X, 0.65, a.Y), Vector3.new(b.X, 0.65, b.Y)
			p.Size, p.CFrame, p.Transparency =
				Vector3.new(0.55, 0.12, length), CFrame.lookAt((av + bv) / 2, bv), 0.18
		end
		for i = used + 1, #pool do
			pool[i].Transparency = 1
		end
		current = {
			Points = points,
			Centerline = centerline,
			Hint = hint,
			Distance = direct * 0.28,
			Mode = mode,
		}
		return current
	end
	function nav.get(): any
		return current
	end
	function nav.destroy()
		model:Destroy()
		table.clear(pool)
	end
	return nav
end
return Navigation
