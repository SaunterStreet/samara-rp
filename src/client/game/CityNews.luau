--!strict
local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local Text = require(RS.Shared.localization.Text)

local CityNews = {}
local encoded: string? = nil
local edition: any = nil
local jobsByPlace: { [string]: string } = {
	Depot = "Courier",
	MopedCourier = "Courier",
	Pizzeria = "Courier",
	PostOffice = "Postal",
	Workshop = "Factory",
	FreightOffice = "CarCourier",
}
-- This attribute is the server's public edition and changes at UTC midnight.
function CityNews.current(): any
	local raw = RS:GetAttribute("CityNews")
	if type(raw) == "string" and raw ~= encoded then
		encoded, edition = raw, Http:JSONDecode(raw)
	end
	return edition
end
local function market(news: any): string
	if not news then
		return ""
	end
	local offers = {}
	for _, row in news.Demand do
		table.insert(
			offers,
			Text.format(
				"News.Offer",
				{ role = Text.text("News.Job." .. row.Job), percent = row.Percent }
			)
		)
	end
	return Text.format("News.Headline", { jobs = table.concat(offers, ", ") })
end
local function festive(news: any): string?
	if not news then
		return nil
	end
	local day = RS:GetAttribute("SeasonalNewsDay") or news.HolidayDay or 0
	if day == 1 then
		return Text.text("Winter.NewsOpening")
	end
	if day == 31 then
		return Text.text("Winter.NewsEve")
	end
	if day > 1 and day < 31 then
		return Text.format("Winter.NewsGift", { day = day })
	end
	return nil
end
function CityNews.summary(news: any): string
	return festive(news) or market(news)
end
function CityNews.details(news: any): string
	if not news then
		return ""
	end
	local lead = festive(news)
	return (if lead then lead .. "\n" else "")
		.. market(news)
		.. "\n"
		.. Text.format("News.XP", { role = Text.text("News.Job." .. news.XPJob) })
end
function CityNews.percent(news: any, point: any): number
	if not news or point.Category ~= "Work" then
		return 0
	end
	local place = point.Place or point.Id
	local job = jobsByPlace[place] or place
	for _, row in news.Demand do
		if row.Job == job then
			return row.Percent
		end
	end
	return 0
end
-- The map only creates this small badge for jobs in demand.
function CityNews.mark(pin: Frame, percent: number)
	local label = pin:FindFirstChild("Demand")
	if percent == 0 then
		if label then
			label:Destroy()
		end
	elseif not label then
		local fire = Instance.new("TextLabel")
		fire.Name, fire.BackgroundTransparency, fire.Text, fire.TextSize =
			"Demand", 1, utf8.char(0x1F525), 16
		fire.AnchorPoint, fire.Position, fire.Size =
			Vector2.new(0.5, 0.5), UDim2.fromScale(0.92, 0.15), UDim2.fromOffset(18, 18)
		fire.ZIndex, fire.Parent = pin.ZIndex + 1, pin
	end
end
return table.freeze(CityNews)
