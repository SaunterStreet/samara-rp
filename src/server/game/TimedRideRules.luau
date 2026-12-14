--!strict
local Rules = {}

function Rules.destination(line: any, origin: string, target: string): any
	if not line or origin == target then
		return nil
	end
	local reachedOrigin = false
	for _, stop in line.Stops do
		if stop.Id == origin then
			reachedOrigin = true
		elseif reachedOrigin and stop.Id == target then
			return stop
		end
	end
	return nil
end

-- Scheduled lines run to a terminus. A driver past this platform cannot collect the rider.
function Rules.approach(work: any, originId: string): (number?, number?)
	local dwell = 0
	for i = work.stop, #work.stops do
		local platform = work.stops[i]
		if platform.Id == originId then
			local distance = math.max(0, platform.Progress - work.progress)
			return distance, math.ceil(distance / 25) + dwell
		end
		dwell += platform.Dwell
	end
	return nil, nil
end

function Rules.available(
	session: any,
	blocked: boolean,
	distance: number,
	seated: boolean,
	inside: boolean
): boolean
	return not blocked
		and not seated
		and not inside
		and distance <= 15
		and not session.job
		and not session.factoryJob
		and not session.occupation
		and not session.transportJob
		and not session.taxiShift
		and not session.transitRide
		and not session.exam
		and not session.testDrive
		and not session.refuel
		and not session.profileChanging
		and not session.arrivalActive
end

-- This ticket can only contain a server-selected outdoor destination. Saving it
-- together with the debit lets a new character finish a paid trip after a disconnect.
function Rules.validDestination(target: any): boolean
	if
		type(target) ~= "table"
		or type(target.Name) ~= "string"
		or #target.Name < 1
		or #target.Name > 256
	then
		return false
	end
	for _, coord in { "X", "Y", "Z" } do
		local n = target[coord]
		if type(n) ~= "number" or not (math.abs(n) <= 1e7) then
			return false
		end
	end
	return target.Y >= -80
end

function Rules.purchase(
	data: any,
	id: string,
	kind: string,
	fare: number,
	target: any
): (boolean, string)
	if not Rules.validDestination(target) then
		return false, "InvalidDestination"
	end
	local count = 0
	for key, receipt in data.TransitReceipts do
		if key == id then
			local saved = receipt.Target
			if
				receipt.State == "Arriving"
				and receipt.Kind == kind
				and receipt.Amount == fare
				and saved.X == target.X
				and saved.Y == target.Y
				and saved.Z == target.Z
				and saved.Name == target.Name
			then
				return true, "Purchased"
			end
			return false, "TransitReceiptMismatch"
		end
		if receipt.State == "Arriving" then
			return false, "ArrivalPending"
		end
		count += 1
	end
	if count >= 16 then
		return false, "ReceiptLimit"
	end
	if data.Balance < fare then
		return false, "NotEnoughMoney"
	end
	data.Balance -= fare
	data.TransitReceipts[id] = { Kind = kind, State = "Arriving", Amount = fare, Target = target }
	return true, "Purchased"
end

function Rules.arrival(data: any): (string?, any)
	for id, receipt in data.TransitReceipts or {} do
		if receipt.State == "Arriving" then
			return id, receipt
		end
	end
	return nil, nil
end

function Rules.acknowledge(data: any, id: string): (boolean, string)
	local receipt = data.TransitReceipts[id]
	if receipt and receipt.State ~= "Arriving" then
		return false, "TransitReceiptMismatch"
	end
	data.TransitReceipts[id] = nil
	return true, "Delivered"
end

function Rules.step(now: number, due: number, valid: boolean, live: boolean): string
	if not valid then
		return "Cancel"
	end
	if live then
		return "Live"
	end
	return if now >= due then "Depart" else "Wait"
end
return table.freeze(Rules)
