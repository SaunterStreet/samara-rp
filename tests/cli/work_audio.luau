--!strict
local work = require("../../src/client/audio/WorkCues")
local function state(fields: any): any
	local data: any =
		{ Ready = true, ProfileRevision = 0, Career = { Earned = 120 }, Balance = 9000 }
	for k, v in fields do
		data[k] = v
	end
	return data
end
local function expect(a: any, b: any, keys: string)
	local out = {}
	work.compare(a, b, function(k)
		table.insert(out, k)
	end)
	assert(
		table.concat(out, ",") == keys,
		string.format("expected %s, heard %s", keys, table.concat(out, ","))
	)
end
local empty = state({})
local paid = { Earned = 155 }
expect(nil, empty, "")
expect(empty, state({ Balance = 99999 }), "")
expect(empty, state({ Career = paid, ProfileRevision = 1 }), "")
expect(empty, state({ Ready = false }), "")
expect(empty, state({ Career = paid }), "Wage")
local order = state({ Order = { Id = "courier-3" } })
expect(empty, order, "Package")
expect(order, order, "")
expect(order, empty, "")
expect(order, state({ CourierReturn = { Pending = true }, Career = paid }), "Doorbell,Wage")
local function occ(kind: string, i: number, hold: number?)
	return state({
		OccupationTask = { Id = "op", Kind = kind, Index = i, Count = 4, Progress = hold },
	})
end
expect(occ("postal", 1), occ("postal", 2), "PaperSort")
expect(occ("postal", 4), empty, "")
expect(occ("postal", 4), state({ Career = paid }), "Stamp,Wage")
expect(occ("construction", 2), occ("construction", 3), "PowerTool")
expect(occ("construction", 3), occ("construction", 4), "CraneBell")
expect(occ("mechanic", 1), occ("mechanic", 2), "Hood")
expect(occ("mechanic", 2), occ("mechanic", 3), "Jack")
expect(occ("mechanic", 3), occ("mechanic", 3, 0), "Wrench")
expect(occ("mechanic", 3, 0), occ("mechanic", 3, 0.3), "")
expect(occ("mechanic", 3, 1), occ("mechanic", 4), "")
local function road(kind: string, stage: string, i: number)
	return state({
		TransportWork = { Task = { Id = "truck", Kind = kind, Stage = stage, Index = i } },
	})
end
expect(road("Sanitation", "Lift", 3), road("Sanitation", "Drop", 4), "Hydraulics")
expect(road("Sanitation", "Drop", 4), road("Sanitation", "Drive", 5), "Bin")
expect(road("Sanitation", "Lift", 3), empty, "")
expect(road("CarCourier", "Carry", 8), road("CarCourier", "Drive", 9), "Doorbell")
expect(empty, state({ FactoryJob = true }), "ShiftBell")
local function factory(i: number, station: string)
	return state({ FactoryTask = { Id = "F", Index = i, Count = 4, Station = station } })
end
expect(factory(1, "Blank"), factory(2, "Fold"), "FactoryMachine")
expect(factory(4, "Dispatch"), state({ Career = paid }), "Conveyor,Wage")
local function taxi(s: string)
	return state({ Taxi = { Shift = true, Trip = { Id = "T", State = s } } })
end
expect(empty, taxi("Pickup"), "TaxiAccept")
expect(taxi("Boarding"), taxi("Driving"), "DoorClose")
expect(taxi("Boarding"), taxi("Pickup"), "")
expect(taxi("Driving"), taxi("Driving"), "")
local practice = state({ Exam = { Phase = "Practice", Index = 1 } })
expect(empty, practice, "ExamStart")
expect(practice, state({ Exam = { Phase = "Practice", Index = 2 } }), "ExamFinish")
expect(practice, empty, "")
local finalExercise = state({ Exam = { Phase = "Practice", Index = 6 } })
expect(finalExercise, state({ LicenseB = true }), "ExamFinish")
expect(finalExercise, state({ LicenseB = true, Exam = { Phase = "PracticeReady" } }), "")
local function garage(status: string?)
	return state({
		PersonalTransport = {
			Cars = if status then { { Id = "Car", Status = status } } else {},
		},
	})
end
expect(garage(nil), garage("Garage"), "Keys")
expect(garage("Recovery"), garage("Impounded"), "Winch")
expect(garage("Impounded"), garage("Parked"), "Tow")
print(
	"PASS work audio: confirmed steps, wage ledger, repeated snapshots, cancellations and profile replacement"
)
