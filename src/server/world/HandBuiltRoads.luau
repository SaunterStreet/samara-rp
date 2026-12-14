--!strict
local Navigation = require(game.ReplicatedStorage.Shared.world.NavigationGraph)
local Roads = {}
function Roads.read(folder: Instance?): any
	local roads = {}
	for _, p in if folder then folder:GetDescendants() else {} do
		if not p:IsA("BasePart") or p:GetAttribute("MapRoad") == false then
			continue
		end
		local size, cf = p.Size, p.CFrame
		local alongZ = p:GetAttribute("RoadAxis") == "Z"
		local width = if alongZ then size.X else math.min(size.X, size.Z)
		if
			p:GetAttribute("MapRoad") ~= true
			and (not p.CanCollide or width < 3 or size.Y >= width or math.abs(cf.UpVector.Y) < 0.8)
		then
			continue
		end
		local axis = if not alongZ and size.X >= size.Z
			then cf.XVector * size.X / 2
			else cf.ZVector * size.Z / 2
		local a, b = p.Position - axis, p.Position + axis
		table.insert(roads, {
			Name = p.Name,
			Width = width,
			Points = { { a.X, a.Z }, { b.X, b.Z } },
			Pedestrian = p:GetAttribute("Pedestrian") == true,
		})
	end
	local graph = { nodes = {}, edges = {} }
	for _, pedestrian in { false, true } do
		local mesh = Navigation.new(roads, pedestrian)
		local offset = #graph.nodes
		for _, v in mesh.Nodes do
			table.insert(graph.nodes, { v.X, v.Y })
		end
		for _, e in mesh.Edges do
			local a, b = e.a + offset, e.b + offset
			table.insert(graph.edges, { a, b, e.length, e.width, pedestrian })
			table.insert(graph.edges, { b, a, e.length, e.width, pedestrian })
		end
	end
	return roads, graph
end
return Roads
