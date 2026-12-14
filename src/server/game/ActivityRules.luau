--!strict

-- Private boundary policy, not an authorization grant. Other eligibility,
-- distance, ownership and payload checks still belong to canonical handlers.
local Rules = {}
local practiceStarts = table.freeze({
	JobStart = true,
	FactoryStart = true,
	TransportStart = true,
	TaxiStart = true,
	TaxiRequest = true,
	TransitBoard = true,
})

function Rules.blocksPractice(exam: any, action: any): boolean
	return type(exam) == "table"
		and (exam.phase == "Practice" or exam.phase == "Award")
		and type(action) == "string"
		and practiceStarts[action] == true
end

return table.freeze(Rules)
