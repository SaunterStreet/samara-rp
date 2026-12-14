--!strict
-- A phone is only ever bought in the phone shop. Bought handsets stay owned.
local Rules = {}

-- Older builds handed out a free "Starter" handset with the passport. Take that
-- free handset back (it was never paid for) and reopen the "buy a phone" story
-- step, so the player is sent to the shop. Paid handsets are kept.
function Rules.revokeFree(data: any): boolean
	local i = data.Immersion
	if i.PhoneModel ~= "Starter" then
		return false
	end
	for id, owned in i.OwnedPhones or {} do
		if owned == true and id ~= "Starter" then
			i.PhoneModel = id
			return true
		end
	end
	i.PhoneModel = nil
	i.PhoneCase = nil
	data.Civic.Phone = false
	data.Quests.Completed.Phone = nil
	local story = data.Quests.Story
	if story then
		story.Done.Phone = nil
		story.Rewards.Phone = nil
		story.Skipped.Phone = nil
	end
	return true
end

function Rules.choose(data: any, id: string, price: number): (boolean, string)
	local i = data.Immersion
	if not data.Civic.Passport then
		return false, "NeedPassport"
	end
	if id == i.PhoneModel then
		return false, "AlreadySelected"
	end
	i.OwnedPhones = i.OwnedPhones or {}
	if i.PhoneModel then
		i.OwnedPhones[i.PhoneModel] = true
	end
	if not i.OwnedPhones[id] then
		if data.Balance < price then
			return false, "NotEnoughMoney"
		end
		data.Balance -= price
		i.OwnedPhones[id] = true
	end
	i.PhoneModel = id
	data.Civic.Phone = true
	return true, "PhoneSelected"
end

Rules.casePrices = table.freeze({ Birch = 65, River = 75, Clay = 85 })
function Rules.chooseCase(data: any, id: any): (boolean, string)
	local price = type(id) == "string" and Rules.casePrices[id]
	if not price then
		return false, "Invalid"
	end
	local i = data.Immersion
	if not data.Civic.Phone then
		return false, "NeedPassport"
	end
	if i.PhoneCase == id then
		return false, "AlreadySelected"
	end
	i.OwnedPhoneCases = i.OwnedPhoneCases or {}
	if not i.OwnedPhoneCases[id] then
		if data.Balance < price then
			return false, "NotEnoughMoney"
		end
		data.Balance -= price
		i.OwnedPhoneCases[id] = true
	end
	i.PhoneCase = id
	return true, "CaseSelected"
end
return table.freeze(Rules)
