--!strict
-- Only compare successive authoritative snapshots of the same loaded profile.
-- UI refreshes, rejected commands and cancelled shifts have no successful step.
local Cues = {}
type Emit = (string, any?) -> ()

local function advanced(before: any, after: any, paid: boolean): boolean
	if not before then
		return false
	end
	return if after and before.Id == after.Id
		then after.Index > before.Index
		else paid and before.Index == before.Count
end

local function occupation(before: any, after: any, paid: boolean, emit: Emit)
	if not before then
		return
	end
	if before.Kind == "mechanic" and before.Index == 3 then
		if after and before.Id == after.Id and before.Progress == nil and after.Progress ~= nil then
			emit("Wrench")
		end
	elseif advanced(before, after, paid) then
		if before.Kind == "postal" then
			emit(
				if before.Index == before.Count
					then "Stamp"
					elseif before.Index == 1 then "PaperSort"
					else "Package"
			)
		elseif before.Kind == "construction" then
			local key = ({ "Package", "PowerTool", "CraneBell", "PowerTool" })[before.Index]
			if key then
				emit(key)
			end
		elseif before.Kind == "mechanic" and before.Index <= 2 then
			emit(if before.Index == 1 then "Hood" else "Jack")
		end
	end
end

local function fleet(before: any, after: any, paid: boolean, emit: Emit)
	local step = before and before.Task
	local nextStep = after and after.Task
	if not step then
		return
	end
	local complete = nextStep and nextStep.Id == step.Id and nextStep.Index > step.Index
	if not complete and not (paid and (not nextStep or step.Id ~= nextStep.Id)) then
		return
	end
	if step.Kind == "CarCourier" then
		if step.Stage == "Load" or step.Stage == "Take" then
			emit("Package")
		elseif step.Stage == "Carry" then
			emit("Doorbell")
		end
	elseif step.Kind == "Sanitation" then
		if step.Stage == "Attach" or step.Stage == "Drop" then
			emit("Bin")
		elseif step.Stage == "Lift" or step.Stage == "Unload" then
			emit("Hydraulics")
		end
	end
end

local function garage(before: any, after: any, emit: Emit)
	if not before or not after then
		return
	end
	local found = {}
	for _, row in before.Cars do
		found[row.Id] = row
	end
	for _, row in after.Cars do
		local old = found[row.Id]
		if not old then
			emit("Keys")
		elseif old.Status ~= row.Status then
			if row.Status == "Impounded" then
				emit("Winch", old.Position)
			elseif old.Status == "Impounded" then
				emit("Tow", after.Impound)
			end
		end
	end
end

function Cues.compare(before: any, after: any, emit: Emit)
	if
		not before
		or not before.Ready
		or not after.Ready
		or before.ProfileRevision ~= after.ProfileRevision
	then
		return
	end
	local prior = before.Career and before.Career.Earned
	local now = after.Career and after.Career.Earned
	local paid = type(prior) == "number" and type(now) == "number" and now > prior
	if after.Order and (not before.Order or before.Order.Id ~= after.Order.Id) then
		emit("Package")
	end
	if
		before.Order
		and not after.Order
		and (paid or (after.CourierReturn and not before.CourierReturn))
	then
		emit("Doorbell")
	end
	if before.FactoryJob ~= after.FactoryJob and (before.FactoryJob or after.FactoryJob) then
		emit("ShiftBell")
	end
	if advanced(before.FactoryTask, after.FactoryTask, paid) then
		local station = before.FactoryTask.Station
		emit(
			if station == "Dispatch"
					or station == "SortA"
					or station == "SortB"
				then "Conveyor"
				else "FactoryMachine"
		)
	end
	occupation(before.OccupationTask, after.OccupationTask, paid, emit)
	fleet(before.TransportWork, after.TransportWork, paid, emit)
	local oldTrip = before.Taxi and before.Taxi.Trip
	local trip = after.Taxi and after.Taxi.Trip
	if trip and after.Taxi.Shift then
		if
			trip.State == "Pickup"
			and (
				not oldTrip
				or oldTrip.Id ~= trip.Id
				or oldTrip.State == "Escrow"
				or oldTrip.State == "Requested"
			)
		then
			emit("TaxiAccept")
		elseif
			trip.State == "Driving"
			and oldTrip
			and oldTrip.Id == trip.Id
			and oldTrip.State ~= "Driving"
		then
			emit("DoorClose")
		end
	end
	local exam, previousExam = after.Exam, before.Exam
	if exam and exam.Phase == "Practice" then
		if not previousExam or previousExam.Phase ~= "Practice" then
			emit("ExamStart")
		elseif previousExam.Index ~= exam.Index then
			emit("ExamFinish")
		end
	elseif
		previousExam
		and previousExam.Phase == "Practice"
		and (
			(exam and exam.Phase == "Award")
			or (not exam and previousExam.Index == 6 and after.LicenseB == true)
		)
	then
		-- A successful profile write may clear the exam before the award frame
		-- reaches the driver. Cancellation and failed practice keep their phase.
		emit("ExamFinish")
	end
	garage(before.PersonalTransport, after.PersonalTransport, emit)
	if paid then
		emit("Wage")
	end
end
return Cues
