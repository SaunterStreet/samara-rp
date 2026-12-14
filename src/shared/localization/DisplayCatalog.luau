--!strict
-- Baked Studio signs and old assets contain display strings. Compile their
-- canonical catalog forms once. New remote messages can use keys directly.
local Catalog = {}
-- Old Studio signs still carry the pre-rebrand pizza name and editor suffix.
local legacySignKeys = {
	["Text.3baaa29c0d80"] = "Text.fb4521139b91",
	["Text.511e83518d8f"] = "Text.b6be60a6a5df",
	["Text.f0dfb8417337"] = "Text.b6be60a6a5df",
}
local function word(text: string, pos: number): boolean
	if pos < 1 or pos > #text then
		return false
	end
	local b = string.byte(text, pos)
	while pos > 1 and b >= 128 and b < 192 do
		pos -= 1
		b = string.byte(text, pos)
	end
	-- UTF-8 uses two bytes for both Cyrillic letters and punctuation such
	-- as guillemets. Treating quotes as letters prevents adjacent fragments
	-- (for example a quoted colour in a workshop order) from matching.
	if b >= 0xD0 and b <= 0xD4 then
		local tail = string.byte(text, pos + 1)
		return tail ~= nil and tail >= 0x80 and tail <= (if b == 0xD4 then 0xAF else 0xBF)
	end
	return b >= 48 and b <= 57 or b >= 65 and b <= 90 or b >= 97 and b <= 122
end
local function escape(value: string): string
	return (value:gsub("([^%w])", "%%%1"))
end

function Catalog.new(ru: { [string]: string }, en: { [string]: string }): any
	local exact: { [string]: any } = {}
	local byKey: { [string]: any } = {}
	local buckets: { [string]: { any } } = {}
	local templates: { any } = {}
	local cache: { [string]: any } = {}
	local count = 0
	local function register(value: string, key: string, canonical: boolean)
		key = legacySignKeys[key] or key
		if value == "" or exact[value] then
			return
		end
		-- A printed amount is data shared by both languages. Reversing the
		-- English rendering of a legacy suffix here changes an already
		-- formatted Russian amount, including when it is embedded in a card.
		if not canonical and value:match("^%s*[+-]?[%d%s.,]*₽%s*$") then
			return
		end
		local message = byKey[key]
		if not message then
			message = table.freeze({ _key = key })
			byKey[key] = message
		end
		exact[value] = message

		local pieces, args, types = {}, {}, {}
		local cursor, fixed, positional = 1, 0, false
		while true do
			local a, b, name = value:find("{([%w_]+)}", cursor)
			local ca, cb, formatType = value:find("%%[+%-%d.]*([dsf])", cursor)
			local printf = ca and (not a or ca < a)
			if printf then
				a, b, name = ca, cb, tostring(#args + 1)
				positional = true
			end
			if not a or not b then
				break
			end
			local literal = value:sub(cursor, a - 1)
			fixed += #literal
			table.insert(pieces, escape(literal))
			local kind = if printf then formatType else ""
			table.insert(
				pieces,
				if kind == "d" then "(%-?%d+)" elseif kind == "f" then "(%-?%d+[.,]?%d*)" else "(.-)"
			)
			table.insert(types, kind)
			table.insert(args, name)
			cursor = b + 1
		end
		if #args > 0 then
			local tail = value:sub(cursor)
			table.insert(pieces, escape(tail))
			if fixed + #tail >= 3 then
				table.insert(templates, {
					key = key,
					args = args,
					types = types,
					positional = positional,
					pattern = "^" .. table.concat(pieces) .. "$",
					length = fixed + #tail,
					source = canonical,
				})
			end
			return
		end
		if #value < 3 or value:match("^%s*$") then
			return
		end
		local index = value:sub(1, 3)
		buckets[index] = buckets[index] or {}
		table.insert(buckets[index], { value = value, key = key })
	end
	local ordered = {}
	for key in ru do
		table.insert(ordered, key)
	end
	table.sort(ordered)
	for _, key in ordered do
		register(ru[key], key, true)
	end
	for _, key in ordered do
		if en[key] then
			register(en[key], key, false)
		end
	end
	for _, items in buckets do
		table.sort(items, function(a, b)
			return #a.value > #b.value
		end)
	end
	table.sort(templates, function(a, b)
		return a.length > b.length
	end)
	local function pack(value: string): any
		if exact[value] then
			return exact[value]
		end
		if cache[value] then
			return cache[value]
		end
		if #value > 8192 or (not value:find("[\128-\255]") and not value:find("%a")) then
			return value
		end
		local result: any = value
		for _, entry in templates do
			local values = { value:match(entry.pattern) }
			if #values == #entry.args then
				local params = {}
				for i, name in entry.args do
					if entry.positional then
						params[i] = if entry.types[i] == "s"
							then values[i]
							else tonumber((values[i]:gsub(",", ".")))
					else
						params[name] = values[i]
					end
				end
				result = if entry.positional
					then { _key = entry.key, values = params }
					else { _key = entry.key, args = params }
				break
			end
		end
		if type(result) == "string" then
			local parts = {}
			local pos, unchanged = 1, 1
			while pos <= #value do
				local hit = nil
				for _, item in buckets[value:sub(pos, pos + 2)] or {} do
					local s = item.value
					local last = pos + #s - 1
					if
						value:sub(pos, last) == s
						and not (word(s, 1) and word(value, pos - 1))
						and not (word(s, #s) and word(value, last + 1))
					then
						hit = item
						break
					end
				end
				if hit then
					if unchanged < pos then
						table.insert(parts, value:sub(unchanged, pos - 1))
					end
					table.insert(parts, byKey[hit.key])
					pos += #hit.value
					unchanged = pos
				else
					pos += 1
				end
			end
			if #parts > 0 then
				if unchanged <= #value then
					table.insert(parts, value:sub(unchanged))
				end
				result = { _parts = parts }
			end
		end
		count += 1
		if count > 2048 then
			table.clear(cache)
			count = 1
		end
		cache[value] = result
		return result
	end
	return { pack = pack }
end

return table.freeze(Catalog)
