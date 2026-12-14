--!strict

-- Engine-backed tests with isolated server-memory adapter; no real DataStore writes.
local base = game.ServerScriptService.Server.data
local Memory = require(base.MemoryAdapter)
local Profiles = require(base.ProfileStore)
local Schema = require(base.ProfileSchema)
local Config = require(base.Parent.game.GameConfig)
local adapter = Memory.new()
local a, b = Profiles.new(adapter), Profiles.new(adapter)
local checks = {}
local function check(name: string, value: boolean)
	assert(value, name)
	table.insert(checks, name)
end
local function credit(data: any): (boolean, string)
	data.Balance += 900
	return true, "Paid"
end
check("open_new", a:open(101))
check("starting_balance", a:get(101).Balance == Config.StartingBalance)
local opened, reason = b:open(101)
check("second_session_locked", not opened and reason == "SessionLocked")
check("salary", a:apply(101, "order-one", credit))
check(
	"same_order_replayed",
	a:apply(101, "order-one", credit) and a:get(101).Balance == Config.StartingBalance + 900
)
adapter.failAfter = 1
check(
	"unknown_write_retry_same_operation",
	a:apply(101, "order-two", credit) and a:get(101).Balance == Config.StartingBalance + 1800
)
local purchased, purchaseReason = a:apply(101, "buy", function(data)
	if data.Balance < Config.CarPrice then
		return false, "NotEnoughMoney"
	end
	data.Balance -= Config.CarPrice
	data.Owned.volna = true
	return true, "Bought"
end)
check(
	"insufficient_funds_atomic",
	not purchased and purchaseReason == "NotEnoughMoney" and not a:get(101).Owned.volna
)
check(
	"fixture_credit",
	a:apply(101, "fixture-funds", function(data)
		data.Balance += 100000
		return true, "Fixture"
	end)
)
adapter.failAfter = 1
local function buy(data: any): (boolean, string)
	if data.Owned.volna then
		return false, "Owned"
	end
	data.Balance -= Config.CarPrice
	data.Owned.volna = true
	return true, "Bought"
end
check("purchase_after_unknown_write", a:apply(101, "purchase:volna", buy))
local balance = a:get(101).Balance
check(
	"repeat_purchase_no_deduction",
	a:apply(101, "purchase:volna", buy) and a:get(101).Balance == balance
)
check("release", a:close(101))
check("rejoin_adapter", b:open(101) and b:get(101).Balance == balance and b:get(101).Owned.volna)
check(
	"separate_profiles",
	a:open(102) and a:get(102).Balance == Config.StartingBalance and not a:get(102).Owned.volna
)
adapter.failBefore = 3
check("all_failures_freeze", not a:apply(102, "unresolved", credit) and a:get(102) == nil)
a:close(102)
adapter.records.Player_103 = { Version = 999, Balance = 9999 }
check("invalid_profile_not_replaced", not a:open(103) and adapter.records.Player_103.Version == 999)
adapter.records.Player_104 = Schema.new()
adapter.records.Player_104.Lease = { Token = "old", Expires = os.time() - 1 }
check("expired_lease_recovery", a:open(104))
adapter.records.Player_104.Lease = { Token = "new-writer", Expires = os.time() + 120 }
check(
	"stale_writer_fenced",
	not a:apply(104, "stale", credit)
		and adapter.records.Player_104.Balance == Config.StartingBalance
)
b:close(101)
a:close(104)
check("unknown_final_outcome_setup", a:open(105))
adapter.failAfter = 3
check(
	"unknown_final_outcome_freezes",
	not a:apply(105, "committed-unknown", credit) and a:get(105) == nil
)
a:close(105)
check(
	"unknown_commit_recovered_once",
	b:open(105) and b:get(105).Balance == Config.StartingBalance + 900
)
b:close(105)
check("disconnect_during_purchase_setup", a:open(106))
a:apply(106, "fixture", function(data)
	data.Balance += 100000
	return true, "Fixture"
end)
local update = adapter.update
adapter.update = function(self: any, key: string, transform: (any) -> any): any
	if key == "Player_106" then
		task.wait(0.12)
	end
	return update(self, key, transform)
end
local buying = true
task.spawn(function()
	a:apply(106, "purchase:volna", buy)
	buying = false
end)
task.wait(0.03)
check("close_waits_inflight_purchase", a:close(106) and not buying)
check(
	"purchase_recovered_after_close",
	b:open(106)
		and b:get(106).Owned.volna
		and b:get(106).Balance == Config.StartingBalance + 100000 - Config.CarPrice
)
b:close(106)
local legacy = Schema.new()
legacy.Version, legacy.LicenseB, legacy.TutorialDone = 1, nil, nil
legacy.Balance, legacy.Owned.volna = 12345, true
adapter.records.Player_107 = legacy
check(
	"v1_migration_preserves_money_and_car",
	a:open(107)
		and a:get(107).Version == Schema.new().Version
		and a:get(107).Household.Home.Tenure == "None"
		and a:get(107).Garage.Cars.volna ~= nil
		and a:get(107).Balance == 12345
		and a:get(107).Owned.volna
		and not a:get(107).LicenseB
)
check(
	"license_committed_once",
	a:apply(107, "license:B", function(data)
		data.LicenseB = true
		return true, "Issued"
	end)
)
check(
	"tutorial_committed",
	a:apply(107, "tutorial:done", function(data)
		data.TutorialDone = true
		return true, "Done"
	end)
)
a:close(107)
check(
	"license_and_tutorial_survive_adapter_reopen",
	b:open(107) and b:get(107).LicenseB and b:get(107).TutorialDone and b:get(107).Balance == 12345
)
b:close(107)
adapter.records.Player_108 = Schema.new()
adapter.records.Player_108.LicenseB = "true"
check(
	"invalid_license_rejected_without_overwrite",
	not a:open(108) and adapter.records.Player_108.LicenseB == "true"
)
return {
	passed = #checks,
	checks = checks,
	storage = "isolated MemoryAdapter; not real persistence",
}
