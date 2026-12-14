--!strict
local Avatar = {}
local fields = {
	"Head",
	"Face",
	"Torso",
	"LeftArm",
	"RightArm",
	"LeftLeg",
	"RightLeg",
	"Shirt",
	"Pants",
	"GraphicTShirt",
	"HatAccessory",
	"HairAccessory",
	"FaceAccessory",
	"NeckAccessory",
	"ShouldersAccessory",
	"FrontAccessory",
	"BackAccessory",
	"WaistAccessory",
	"BodyTypeScale",
	"DepthScale",
	"HeadScale",
	"HeightScale",
	"ProportionScale",
	"WidthScale",
}
local colors =
	{ "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" }
function Avatar.capture(human: Humanoid): any
	local d = human:GetAppliedDescription()
	local values: any = { Rig = if human.RigType == Enum.HumanoidRigType.R6 then "R6" else "R15" }
	for _, key in fields do
		values[key] = (d :: any)[key]
	end
	for _, key in colors do
		values[key] = (d :: any)[key]:ToHex()
	end
	-- Layered clothing is serialized as Roblox-generated JSON; never supplied by clients.
	local accessories = d:GetAccessories(false)
	while #accessories > 12 do
		table.remove(accessories)
	end
	for _, entry in accessories do
		entry.AccessoryType = entry.AccessoryType.Name
	end
	values.Accessories = game:GetService("HttpService"):JSONEncode(accessories)
	d:Destroy()
	return values
end
function Avatar.description(values: any): HumanoidDescription
	local d = Instance.new("HumanoidDescription")
	for _, key in fields do
		if values[key] ~= nil then
			(d :: any)[key] = values[key]
		end
	end
	for _, key in colors do
		if type(values[key]) == "string" then
			(d :: any)[key] = Color3.fromHex(values[key])
		end
	end
	if type(values.Accessories) == "string" then
		local ok, a = pcall(function()
			return game:GetService("HttpService"):JSONDecode(values.Accessories)
		end)
		if ok then
			for _, entry in a do
				if type(entry.AccessoryType) == "string" then
					entry.AccessoryType = Enum.AccessoryType[entry.AccessoryType]
				end
			end
			pcall(function()
				d:SetAccessories(a, false)
			end)
		end
	end
	return d
end
return Avatar
