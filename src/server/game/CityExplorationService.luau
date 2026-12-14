--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Three real landmark forecourts. No client visit command, XP, money or permanent loop.
local Map = require(game:GetService("ReplicatedStorage").Shared.world.WorldGeography)
local Civic = require(script.Parent.CivicProgression)
local Service = {}
local sites = {
	{
		Id = "RailStation",
		Asset = "SamaraRailStation",
		Fact = "ExploreStation",
		Title = L10n.source("Text.fcef50ca070b"),
	},
	{
		Id = "Soyuz",
		Asset = "SoyuzMuseum",
		Fact = "ExploreSoyuz",
		Title = L10n.source("Text.81bf7d8e462d"),
	},
	{
		Id = "Opera",
		Asset = "KuibyshevOpera",
		Fact = "ExploreOpera",
		Title = L10n.source("Text.7a106baa0d89"),
	},
}
local function actor(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local human = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not human or human.Health <= 0 then
		return nil, nil
	end
	for _, n in { root.Position.X, root.Position.Y, root.Position.Z } do
		if n ~= n or math.abs(n) > 10000 then
			return nil, nil
		end
	end
	return root, human
end
function Service.new(context: any): any
	local city, profiles = context.city, context.profiles
	assert(city and profiles, "Exploration needs actual city and profiles")
	local clock = context.clock or os.clock
	local notify = context.notify or function(_player: Player, _message: string) end
	local targets = {}
	if city.registry and city.registry.Exploration then
		for _, target in city.registry.Exploration do
			table.insert(targets, table.clone(target))
		end
	end
	for _, site in sites do
		if city.registry then
			break
		end
		for _, building in Map.Buildings do
			if building.Id ~= site.Id or building.Asset ~= site.Asset then
				continue
			end
			local visual = city.model and city.model:FindFirstChild(site.Id)
			if
				not visual
				or not visual:IsA("Model")
				or visual:GetAttribute("BuildingId") ~= site.Id
				or not visual:FindFirstChildWhichIsA("BasePart", true)
			then
				break
			end
			local frame = CFrame.new(building.X, 0, building.Z)
				* CFrame.Angles(0, math.rad(building.Yaw or 0), 0)
			local position = (frame * CFrame.new(0, 1, -building.D / 2 - 10)).Position
			table.insert(targets, {
				Id = site.Id,
				Fact = site.Fact,
				Title = site.Title,
				Position = position,
				Radius = 18,
			})
			break
		end
	end
	local available = #targets == 3
	local api = {}
	function api.targets(): { any }
		local result = {}
		if available then
			for _, target in targets do
				table.insert(result, table.clone(target))
			end
		end
		return result
	end
	local function reset(observation: any)
		observation.site, observation.dwell = nil, 0
	end
	local function save(player: Player, observation: any)
		local fact = observation.pending
		if not fact or observation.saving then
			return
		end
		observation.saving, observation.retryAt = true, clock() + 2
		local safe, ok = pcall(function()
			return profiles:apply(player.UserId, "explore:" .. fact, function(data)
				if data.Quests.Completed[fact] then
					return false, "AlreadyVisited"
				end
				if not Civic.event(data, fact) then
					return false, "QuestHistoryFull"
				end
				return true, "LandmarkVisited"
			end)
		end)
		observation.saving = false
		local after = profiles:get(player.UserId)
		if after and after.Quests.Completed[fact] then
			observation.pending = nil
			reset(observation)
			if safe and ok then
				notify(player, L10n.source("Text.3319e3273bbe"))
			end
		end
	end
	function api.tick(player: Player, session: any, _dt: number)
		if not available then
			return
		end
		local now = clock()
		local root, human = actor(player)
		local current = session.exploration
		if not current then
			current = {
				last = now,
				position = if root then root.Position else Vector3.zero,
				character = player.Character,
				dwell = 0,
				cooldown = now,
			}
			session.exploration = current
			return
		end
		if current.pending then
			if now >= (current.retryAt or 0) then
				save(player, current)
			end
			return
		end
		local elapsed, previous = now - current.last, current.position
		current.last, current.position = now, if root then root.Position else previous
		if current.character ~= player.Character then
			current.character = player.Character
			current.cooldown = now + 2
			reset(current)
			return
		end
		if
			not root
			or not human
			or human.SeatPart
			or human.Sit
			or elapsed <= 0
			or elapsed > 0.75
		then
			reset(current)
			return
		end
		local moved = (root.Position - previous).Magnitude
		local velocity = root.AssemblyLinearVelocity.Magnitude
		if moved / elapsed > 28 or velocity ~= velocity or velocity > 28 then
			current.cooldown = now + 2
			reset(current)
			return
		end
		if
			now < current.cooldown
			or moved > 0.15
			or velocity >= 1
			or human.MoveDirection.Magnitude >= 0.1
		then
			reset(current)
			return
		end
		local data = profiles:get(player.UserId)
		if not data then
			reset(current)
			return
		end
		for _, target in targets do
			if
				not data.Quests.Completed[target.Fact]
				and (root.Position - target.Position).Magnitude <= target.Radius
			then
				if current.site ~= target.Fact then
					current.site, current.dwell = target.Fact, 0
				end
				current.dwell = math.min(2, current.dwell + math.min(elapsed, 0.5))
				if current.dwell >= 2 then
					current.pending = target.Fact
					save(player, current)
				end
				return
			end
		end
		reset(current)
	end
	function api.snapshot(session: any, data: any): any
		local visits, count, nextTarget = {}, 0, nil
		local current = session.exploration
		for _, target in targets do
			local done = data ~= nil and data.Quests.Completed[target.Fact] == true
			if done then
				count += 1
			elseif not nextTarget then
				nextTarget = target
			end
			table.insert(visits, {
				Id = target.Id,
				Title = target.Title,
				Position = target.Position,
				Done = done,
				Progress = if current and current.site == target.Fact
					then math.clamp(current.dwell / 2, 0, 1)
					else 0,
			})
		end
		return {
			Exploration = {
				Available = available,
				VisitedCount = count,
				Total = 3,
				Visits = visits,
				Target = if available and nextTarget then nextTarget.Position else nil,
				Title = if nextTarget then nextTarget.Title else L10n.source("Text.6e1f8015e87f"),
				Completed = count == #sites
					or (data ~= nil and data.Quests.Completed.CityExplorer == true),
				LegacyComplete = data ~= nil
					and data.Quests.Completed.CityExplorer == true
					and count < 3,
			},
		}
	end
	function api.cleanup(_player: Player, session: any)
		session.exploration = nil
	end
	return api
end
return Service
