--!strict
local Text = require(script.Parent.Text)
local Snapshot = {}
-- Wire only presentation values. RPC actions, account names, document fields,
-- route/vehicle IDs and profile keys must retain their exact strings.
local fields = {}
for _, name in
	{
		"Title",
		"Text",
		"Detail",
		"Description",
		"Notice",
		"PayText",
		"Label",
		"Message",
		"StatusText",
		"ActionText",
		"ObjectText",
		"Question",
		"Topic",
		"Feedback",
		"Destination",
		"From",
		"To",
		"Street",
		"Place",
		"Caption",
		"Hint",
		"Name",
		"Class",
		"Choices",
		"StationLabel",
		"StopName",
		"NextStop",
		"Instructions",
		"ReasonText",
		"Employer",
		"Goal",
		"Error",
		"LastResult",
		"RoleTitle",
		"AddressLabel",
		"Lines",
		"Stops",
		"TaskTitle",
		"Summary",
	}
do
	fields[name] = true
end
local verbatim = {
	Passport = true,
	SharedPassport = true,
	Signature = true,
	Players = true,
	DriverName = true,
	FullName = true,
	RiderName = true,
	DisplayName = true,
	PlayerName = true,
	RPName = true,
	DialogueUser = true,
}
local function walk(value: any, field: any, decode: boolean): any
	if type(value) ~= "table" then
		return if not decode
				and type(value) == "string"
				and fields[field]
			then Text.pack(value)
			else value
	end
	if Text.isMessage(value) then
		return if decode then Text.display(value) else value
	end
	if verbatim[field] then
		return value
	end
	local changed = nil
	for k, item in value do
		local result = walk(item, if type(k) == "number" then field else k, decode)
		if result ~= item then
			if not changed then
				changed = table.clone(value)
			end
			changed[k] = result
		end
	end
	return changed or value
end
function Snapshot.pack(state: any): any
	return walk(state, nil, false)
end
function Snapshot.read(state: any): any
	return walk(state, nil, true)
end
return table.freeze(Snapshot)
