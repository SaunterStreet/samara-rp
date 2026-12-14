--!strict
-- Isolated two-client StudioTestService fixture. MemoryAdapter; preapproved test name only.
local Players = game.Players
local p = Players.LocalPlayer
local remote = game.ReplicatedStorage:WaitForChild("Phase2ShareAudit", 45)
if not remote then
	return
end
local screen =
	require(p.PlayerScripts:WaitForChild("Client"):WaitForChild("game").CivicScreens).create(
		p,
		{ request = function() end, navigate = function() end, closeLegacy = function() end }
	)
screen.update({
	Ready = true,
	Balance = 1000,
	CivicFlow = { ArrivalSeen = true, Phones = {} },
	Civic = {},
})
local count = 0
game.ReplicatedStorage:WaitForChild("CivicDocument").OnClientEvent:Connect(function(doc)
	count += 1
	task.wait(1)
	local gui = p.PlayerGui:FindFirstChild("CivicUI")
	local found = false
	if gui then
		for _, v in gui:GetDescendants() do
			if v:IsA("TextLabel") and v.Text == doc.FullName then
				found = true
			end
		end
	end
	remote:FireServer("Received", { Name = doc.FullName, Count = count, UI = found })
end)
task.wait(1)
remote:FireServer("Ready")
