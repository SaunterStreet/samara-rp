--!strict
-- Bind baked objects to the same registry used by the authoring step.
local Factory = {}
function Factory.bind(registry: any): any
	local root = workspace:WaitForChild("CityV2Cluster") :: Model
	local function prompt(site: string, name: string): ProximityPrompt
		local p = root[site]:FindFirstChild(name, true)
		assert(p and p:IsA("ProximityPrompt"), site .. "/" .. name)
		return p
	end
	local bank = registry.Sites.Bank
	local board = root.Bank:FindFirstChild("QueueBoard", true) :: BasePart
	local city: any = {
		model = root,
		registry = registry,
		arrival = registry.Spawn,
		locations = {},
		prompts = {},
		civicScene = {
			Platform = registry.Spawn,
			Exit = registry.Spawn,
			Photo = registry.Sites.Passport.Desk
				+ registry.Sites.Passport.Frame:VectorToWorldSpace(Vector3.new(0, 0, 4)),
			Operator = bank.Desk + bank.Frame:VectorToWorldSpace(Vector3.new(6, 0, 14)),
			OperatorPrompt = prompt("Bank", "BankOperator"),
			ATM = bank.Frame:PointToWorldSpace(Vector3.new(-24, 0, -28)),
			ATMPrompt = prompt("Bank", "ATM"),
			Board = board:FindFirstChildWhichIsA("TextLabel", true),
		},
	}
	for _, id in { "Passport", "Bank", "PhoneShop", "Depot" } do
		city.locations[id] = registry.Sites[id].Desk
		city.prompts[id] = prompt(id, id)
	end
	for _, v in workspace.CityV2Roads:GetDescendants() do
		if v:IsA("SpawnLocation") then
			v.Enabled = false
		end
	end
	game.ServerStorage.CivicPhoneModels:Clone().Parent = game.ReplicatedStorage
	require(game.ServerScriptService.Server.world.InteractionMarkers).prepare(city)
	return city
end
return Factory
