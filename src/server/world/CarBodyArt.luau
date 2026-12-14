--!strict
local Art = {}
local styles: { [string]: string } = {
	VolnaClassicBody = "Classic",
	YantarHatchBody = "Hatch",
	VolnaSedanBody = "Alloy",
	KurganVanBody = "Utility",
	ParkedBusBody = "Utility",
}
function Art.decorate(name: string, model: Model, parent: Instance, frame: CFrame, scale: Vector3)
	if styles[name] then
		parent:SetAttribute("WheelStyle", styles[name])
	end
	if name ~= "VolnaSedanBody" then
		return
	end
	for _, key in { "Visual_5", "Visual_21" } do
		local old = model:FindFirstChild(key)
		if old and old:IsA("BasePart") then
			old.Transparency = 1
		end
	end
	for i = 0, 4 do
		local p = Instance.new("Part")
		p.Name = "FictionalRadiator"
		p.Size = (if i == 0 then Vector3.new(3.9, 1.5, 0.10) else Vector3.new(3.65, 0.08, 0.13))
			* scale
		p.CFrame = frame
			* CFrame.new(
				Vector3.new(0, -0.3 + (if i == 0 then 0 else (i - 2.5) * 0.3), -6.5) * scale
			)
		p.Color = if i == 0 then Color3.fromRGB(25, 29, 32) else Color3.fromRGB(103, 110, 113)
		p.Anchored, p.Massless, p.CanCollide, p.CanQuery, p.CanTouch =
			true, true, false, false, false
		p.Parent = model
	end
end
return Art
