--!strict
-- Compare successive server snapshots; reopening a phone or polling transport
-- cannot turn an existing job or an old notification into a fresh event.
local Notices = {}
local failures = {
	AlreadyOwned = true,
	AlreadySpawned = true,
	NotEnoughMoney = true,
	TooFar = true,
	NotHired = true,
	ActiveOrder = true,
	NoOrder = true,
	NeedVehicle = true,
	NotArrived = true,
	WrongOrder = true,
	ParkingFull = true,
	ExitVehicleFirst = true,
	ProfileBusy = true,
	OutcomeUnknown = true,
	SessionLost = true,
	SessionLocked = true,
	NotOwned = true,
	InvalidRequest = true,
	RouteUnavailable = true,
	WorkRouteUnavailable = true,
	DailyTipLimit = true,
	TipInsufficientFunds = true,
	InvalidTip = true,
	NoCompletedRide = true,
	SocialSettlementPending = true,
	FinishCurrentRide = true,
	InvalidProfile = true,
	StorageUnavailable = true,
	VehicleUnavailable = true,
	OccupantsMustExit = true,
	PassengerUnavailable = true,
	PassengerTooFar = true,
	StopAndOpenDoors = true,
	ScheduledVehicleNotStopped = true,
	ServiceFleetFull = true,
	QuestNotCompleted = true,
}
local success =
	{ PassengerBoarded = true, Bought = true, Spawned = true, Removed = true, JobEnded = true }
function Notices.cue(before: any, now: any): string?
	if not before or not before.Ready or not now.Ready or now.TransitRefresh then
		return nil
	end
	if now.Career and before.Career and now.Career.Level > before.Career.Level then
		return "LevelUp"
	end
	if
		now.Quest
		and before.Quest
		and (now.Quest.CompletedCount or 0) > (before.Quest.CompletedCount or 0)
	then
		return "QuestComplete"
	end
	if
		now.CivicFlow
		and now.CivicFlow.Error
		and now.CivicFlow.Error ~= (before.CivicFlow and before.CivicFlow.Error)
	then
		return "UIError"
	end
	local code = now.NoticeCode
	if failures[code] then
		return "UIError"
	end
	if now.Order and now.Order.Id ~= (before.Order and before.Order.Id) then
		return "IncomingOrder"
	end
	if now.Taxi and now.Taxi.Shift then
		local known = {}
		for _, r in (before.Taxi and before.Taxi.Requests) or {} do
			known[r.Id] = true
		end
		for _, r in now.Taxi.Requests or {} do
			if not known[r.Id] then
				return "IncomingOrder"
			end
		end
	end
	local trip = now.Taxi and now.Taxi.Trip
	local old = before.Taxi and before.Taxi.Trip
	if trip and not now.Taxi.Shift and (not old or old.State ~= trip.State) then
		return "PhoneMessage"
	end
	if success[code] then
		return "UISuccess"
	end
	if
		now.Quest and before.Quest and now.Quest.Id ~= before.Quest.Id
		or code == "JobStarted"
		or code == "OrderTaken"
	then
		return "TaskNotice"
	end
	if now.Balance and before.Balance and now.Balance > before.Balance then
		if not now.Career or not before.Career or now.Career.Earned == before.Career.Earned then
			return "Money"
		end
		return nil -- work settlement already plays Wage
	end
	return if now.Notice and now.Notice ~= before.Notice and code ~= "Ready" then "Notice" else nil
end
return Notices
