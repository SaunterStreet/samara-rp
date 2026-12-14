--!strict
local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local News = require(script.Parent.NewsRules)
local Service = {}
local started = false
function Service.start()
	if started then
		return
	end
	started = true
	local function publish()
		local edition = table.clone(News.snapshot(os.time()))
		edition.HolidayDay = RS:GetAttribute("SeasonalNewsDay") or 0
		RS:SetAttribute("CityNews", Http:JSONEncode(edition))
	end
	local function midnight()
		publish()
		local now = os.time()
		task.delay(math.max(1, 86400 - now % 86400), midnight)
	end
	RS:GetAttributeChangedSignal("SeasonalNewsDay"):Connect(publish)
	midnight()
end
return Service
