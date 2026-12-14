--!strict
local Replicated = game:GetService("ReplicatedStorage")
local Text = require(Replicated.Shared.localization.Text)
local Weekly = {}
Weekly.categories = require(Replicated.Shared.civic.WeeklyCategories)
local cache: { [string]: { expires: number, data: any } } = {}
local reading: { [string]: BindableEvent } = {}

-- Only six possible entries. Both surfaces request the same server-owned snapshots.
function Weekly.read(scope: string, category: string): any
	local key = scope .. category
	local previous = cache[key]
	if
		previous
		and previous.expires > os.clock()
		and previous.data.WeekEnd > workspace:GetServerTimeNow()
	then
		return previous.data
	end
	local pending = reading[key]
	if pending then
		return pending.Event:Wait()
	end
	local signal = Instance.new("BindableEvent")
	reading[key] = signal
	local ok, response = pcall(function()
		local remote = Replicated:WaitForChild("ReadWeeklyRanks", 6)
		return if remote and remote:IsA("RemoteFunction")
			then remote:InvokeServer(scope, category)
			else nil
	end)
	local data = if ok and type(response) == "table" then response else nil
	if data and data.Available then
		cache[key] = { expires = os.clock() + (if scope == "Server" then 10 else 45), data = data }
	end
	reading[key] = nil
	signal:Fire(data)
	task.defer(function()
		signal:Destroy()
	end)
	return data
end

function Weekly.detail(category: string, row: any): string
	if category == "Drivers" then
		return Text.format(
			"Weekly.DriverResult",
			{ passengers = row.Passengers, onTime = row.OnTime, stops = row.Stops }
		)
	end
	return Text.format(
		if category == "Taxi" then "Weekly.Trips" else "Weekly.Deliveries",
		{ n = row.Trips }
	)
end
return table.freeze(Weekly)
