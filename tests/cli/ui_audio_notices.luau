--!strict
local cues = require("../../src/client/audio/UINotices")
local base = {
	Ready = true,
	Balance = 120,
	Career = { Level = 2, Earned = 40 },
	Quest = {
		Id = "Bank",
		CompletedCount = 1,
	},
}
local function changed(values: any): any
	local new = table.clone(base)
	for k, v in values do
		new[k] = v
	end
	return new
end
assert(not cues.cue(nil, base) and not cues.cue(base, base))
assert(cues.cue(base, changed({ Career = { Level = 3, Earned = 40 } })) == "LevelUp")
assert(cues.cue(base, changed({ Quest = { Id = "Phone", CompletedCount = 2 } })) == "QuestComplete")
assert(cues.cue(base, changed({ Order = { Id = "courier-one" } })) == "IncomingOrder")
local onDuty = changed({ Taxi = { Shift = true, Requests = {} } })
local request = changed({ Taxi = { Shift = true, Requests = { { Id = "rider-one" } } } })
assert(cues.cue(onDuty, request) == "IncomingOrder" and not cues.cue(request, request))
assert(
	cues.cue(base, changed({ Taxi = { Trip = { Id = "trip", State = "Accepted" } } }))
		== "PhoneMessage"
)
assert(cues.cue(base, changed({ NoticeCode = "TooFar" })) == "UIError")
assert(cues.cue(base, changed({ NoticeCode = "PassengerBoarded" })) == "UISuccess")
local shift = changed({ Quest = { Id = "Shift", CompletedCount = 1 } })
assert(cues.cue(shift, changed({ NoticeCode = "JobEnded" })) == "UISuccess")
assert(
	cues.cue(shift, changed({ Quest = { Id = "FirstJob", CompletedCount = 2 } })) == "QuestComplete"
)
assert(cues.cue(base, changed({ NoticeCode = "JobStarted" })) == "TaskNotice")
assert(cues.cue(base, changed({ Notice = "hello" })) == "Notice")
assert(cues.cue(base, changed({ Balance = 150 })) == "Money")
assert(not cues.cue(base, changed({ Balance = 150, Career = { Level = 2, Earned = 70 } })))
assert(not cues.cue(base, changed({ TransitRefresh = true, Notice = "hello" })))
print("PASS distinct UI notifications, same-order deduplication and wage isolation")
