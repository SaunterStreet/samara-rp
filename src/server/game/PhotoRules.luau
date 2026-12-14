--!strict
local Rules = { MaxFrames = 18, MaxParts = 24, MaxActors = 5, MaxOffset = 18, MaxBoard = 80 }
local function integer(n: any, low: number, high: number): boolean
	return type(n) == "number" and n >= low and n <= high and n % 1 == 0
end
local function list(a: any, max: number): boolean
	if type(a) ~= "table" or #a > max then
		return false
	end
	local total = 0
	for i in a do
		total += 1
		if total > max or not integer(i, 1, #a) then
			return false
		end
	end
	return total == #a
end
function Rules.id(s: any): boolean
	return type(s) == "string"
		and #s == 36
		and s:match(
				"^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$"
			)
			~= nil
end
local function vector(a: any, extent: number): boolean
	return list(a, 3)
		and #a == 3
		and integer(a[1], -extent, extent)
		and integer(a[2], -extent, extent)
		and integer(a[3], -extent, extent)
end
-- Camera translation is expressed in tenths of a stud relative to the shooter's head.
function Rules.camera(a: any): boolean
	if not list(a, 6) or #a ~= 6 then
		return false
	end
	for i = 1, 3 do
		if not integer(a[i], -180, 180) then
			return false
		end
	end
	return a[1] ^ 2 + a[2] ^ 2 + a[3] ^ 2 <= (Rules.MaxOffset * 10) ^ 2
		and integer(a[4], -180, 180)
		and integer(a[5], -75, 75)
		and integer(a[6], 40, 80)
end
-- Part rows are server-made. Shape, position, size, orientation, RGB, optional trusted mesh and scale.
local function part(r: any): boolean
	return list(r, 8)
		and (#r == 7 or (#r == 8 and integer(r[8], 0, 9007199254740991)))
		and integer(r[1], 1, 4)
		and vector(r[2], 8000)
		and vector(r[3], 12000)
		and math.min(r[3][1], r[3][2], r[3][3]) > 0
		and vector(r[4], 180)
		and integer(r[5], 0, 16777215)
		and integer(r[6], 0, 9007199254740991)
		and vector(r[7], 1000000)
end
local function actor(r: any): boolean
	if not list(r, 8) or (#r ~= 7 and #r ~= 8) then
		return false
	end
	if r[8] then
		local look = r[8]
		if
			not list(look, 2)
			or #look ~= 2
			or not integer(look[1], -1, 16777215)
			or not list(look[2], 10)
		then
			return false
		end
		for _, g in look[2] do
			if
				not list(g, 5)
				or #g ~= 5
				or not integer(g[1], 1, 3)
				or not vector(g[2], 500)
				or not vector(g[3], 600)
				or math.min(g[3][1], g[3][2], g[3][3]) < 1
				or not vector(g[4], 180)
				or not integer(g[5], 0, 16777215)
			then
				return false
			end
		end
	end
	return true
		and integer(r[1], -2147483648, 9007199254740991)
		and vector(r[2], 1200)
		and integer(r[3], -180, 180)
		and integer(r[4], 1, 4)
		and integer(r[5], 0, 16777215)
		and integer(r[6], 0, 16777215)
		and integer(r[7], 0, 16777215)
end
function Rules.frame(f: any): boolean
	if
		type(f) ~= "table"
		or not Rules.id(f.Id)
		or not integer(f.When, 1, 10000000000)
		or not integer(f.Light, 0, 1439)
		or not integer(f.Zone, 1, 3)
		or (f.Spot ~= nil and not integer(f.Spot, 0, 20))
		or not vector(f.Location, 1000000)
		or not Rules.camera(f.Camera)
		or not integer(f.Filter, 1, 4)
		or not integer(f.Ground, 0, 16777215)
		or not integer(f.GroundY, -2000, 0)
		or not list(f.Parts, Rules.MaxParts)
		or not list(f.Actors, Rules.MaxActors)
	then
		return false
	end
	for _, v in f.Parts do
		if not part(v) then
			return false
		end
	end
	for _, v in f.Actors do
		if not actor(v) then
			return false
		end
	end
	return true
end
function Rules.new(): any
	return { Version = 1, Frames = {} }
end
-- Keep the geometry in a bounded encoded record. Ordinary profile copies share the immutable string.
function Rules.record(r: any): boolean
	return type(r) == "table"
		and Rules.id(r.Id)
		and integer(r.When, 1, 10000000000)
		and integer(r.Zone, 1, 3)
		and (r.Spot == nil or integer(r.Spot, 0, 20))
		and vector(r.Location, 1000000)
		and integer(r.Light, 0, 1439)
		and integer(r.People, 0, Rules.MaxActors)
		and type(r.Scene) == "string"
		and #r.Scene > 0
		and #r.Scene <= 12000
end
function Rules.valid(a: any): boolean
	if type(a) ~= "table" or a.Version ~= 1 or not list(a.Frames, Rules.MaxFrames) then
		return false
	end
	local seen = {}
	for _, v in a.Frames do
		if (not Rules.record(v) and not Rules.frame(v)) or seen[v.Id] then
			return false
		end
		seen[v.Id] = true
	end
	return true
end
function Rules.find(a: any, id: string): (any?, number?)
	for i, v in a.Frames do
		if v.Id == id then
			return v, i
		end
	end
	return nil, nil
end
function Rules.add(a: any, f: any): (boolean, string)
	if not Rules.record(f) and not Rules.frame(f) then
		return false, "Invalid"
	end
	if Rules.find(a, f.Id) then
		return true, "Saved"
	end
	if #a.Frames >= Rules.MaxFrames then
		return false, "Full"
	end
	table.insert(a.Frames, 1, f)
	return true, "Saved"
end
function Rules.board(): any
	return { Day = -1, Rows = {} }
end
function Rules.today(b: any, now: number)
	local d = math.floor(now / 86400)
	if b.Day ~= d then
		b.Day = d
		b.Rows = {}
	end
end
function Rules.submit(b: any, uid: number, f: any, now: number): (boolean, string)
	Rules.today(b, now)
	if f.Zone == 3 then
		return false, "Private"
	end
	if math.floor(f.When / 86400) ~= b.Day then
		return false, "Expired"
	end
	if b.Rows[f.Id] then
		return true, "Posted"
	end
	local count, owned = 0, 0
	for _, r in b.Rows do
		count += 1
		if r.Owner == uid then
			owned += 1
		end
	end
	if count >= Rules.MaxBoard or owned >= 3 then
		return false, "BoardFull"
	end
	b.Rows[f.Id] = { Owner = uid, Frame = f, Likes = 0, Voters = {} }
	return true, "Posted"
end
function Rules.like(b: any, uid: number, id: string, now: number): (boolean, string)
	Rules.today(b, now)
	local r = b.Rows[id]
	if not r then
		return false, "Expired"
	end
	if r.Owner == uid then
		return false, "Self"
	end
	if r.Voters[uid] then
		return true, "Liked"
	end
	if r.Likes >= 4096 then
		return false, "BoardFull"
	end
	r.Voters[uid] = true
	r.Likes += 1
	return true, "Liked"
end
function Rules.ranked(b: any, now: number): { any }
	Rules.today(b, now)
	local result = {}
	for _, r in b.Rows do
		table.insert(result, r)
	end
	table.sort(result, function(a, b2)
		return if a.Likes ~= b2.Likes
			then a.Likes > b2.Likes
			elseif a.Frame.When ~= b2.Frame.When then a.Frame.When > b2.Frame.When
			else a.Frame.Id < b2.Frame.Id
	end)
	return result
end
return table.freeze(Rules)
