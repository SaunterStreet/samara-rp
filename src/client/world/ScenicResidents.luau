--!strict
local Collection = game:GetService("CollectionService")
local Run = game:GetService("RunService")
local Players = game:GetService("Players")
local Scenic = {}
type Actor = {
	root: BasePart,
	neck: Motor6D?,
	arm: Motor6D?,
	phase: number,
	gesture: string,
	moving: boolean,
}
function Scenic.start(): () -> ()
	local actors: { [Instance]: Actor } = {}
	local function add(m: Instance)
		if not m:IsA("Model") then
			return
		end
		local root = m:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end
		local neck = m:FindFirstChild("Neck", true)
		local arm = m:FindFirstChild("RightShoulder", true)
		actors[m] = {
			root = root,
			neck = if neck and neck:IsA("Motor6D") then neck else nil,
			arm = if arm and arm:IsA("Motor6D") then arm else nil,
			phase = m:GetAttribute("IdlePhase") or 0,
			gesture = m:GetAttribute("SceneRole") or "",
			moving = false,
		}
	end
	local function rest(actor: Actor)
		if actor.neck then
			actor.neck.Transform = CFrame.identity
		end
		if actor.arm then
			actor.arm.Transform = CFrame.identity
		end
		actor.moving = false
	end
	local adds = Collection:GetInstanceAddedSignal("SamaraScenicResident"):Connect(add)
	local drops = Collection:GetInstanceRemovedSignal("SamaraScenicResident"):Connect(function(m)
		actors[m] = nil
	end)
	for _, v in Collection:GetTagged("SamaraScenicResident") do
		add(v)
	end
	local elapsed = 0
	local tick = Run.PreSimulation:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.12 then
			return
		end
		elapsed = 0
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end
		local now = time()
		for _, a in actors do
			if (a.root.Position - root.Position).Magnitude > 62 then
				if a.moving then
					rest(a)
				end
				continue
			end
			local t = now + a.phase
			if a.neck then
				a.neck.Transform =
					CFrame.fromOrientation(math.sin(t * 0.77) * 0.026, math.sin(t * 0.45) * 0.09, 0)
			end
			if a.arm then
				local amount = if a.gesture == "Sweeper"
					then 0.20
					elseif a.gesture == "Fishing" then 0.08
					else 0.029
				a.arm.Transform = CFrame.Angles(math.sin(t * 1.18) * amount, 0, 0)
			end
			a.moving = true
		end
	end)
	return function()
		tick:Disconnect()
		adds:Disconnect()
		drops:Disconnect()
		for _, a in actors do
			rest(a)
		end
		table.clear(actors)
	end
end
return table.freeze(Scenic)
