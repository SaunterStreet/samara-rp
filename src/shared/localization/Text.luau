--!strict
local Sources: { [string]: string } = require(script.Parent.Sources)
local English: { [string]: string } = require(script.Parent.English)
local Rules = require(script.Parent.LocaleRules)
local Keys: { [string]: string } = require(script.Parent.LocaleKeys)
local DisplayCatalog = require(script.Parent.DisplayCatalog)
local Text = {}
local language = "ru"
local pseudo = false
local listeners: { [(...any) -> ()]: boolean } = {}
local translator: any = nil
local catalog: any = nil
local ruble = utf8.char(0x20BD)

function Text.source(key: string): string
	local source = Sources[key]
	assert(source ~= nil, "Missing localization key: " .. key)
	return source
end
local function template(key: string): string
	local source = Text.source(key)
	return if language == "en" then English[key] or source else source
end
local function unpad(value: string): string
	return if value:find("~]", 1, true) then (value:gsub("%[([^%[%]]-)~+%]", "%1")) else value
end
local function pad(value: string): string
	if not pseudo or value == "" then
		return value
	end
	-- An argument may itself be a localized stop, quantity or distance.
	-- Apply the stress expansion once to the complete rendered sentence.
	local plain = unpad(value)
	return "[" .. plain .. string.rep("~", math.ceil((utf8.len(plain) or #plain) * 0.4)) .. "]"
end
function Text.locale(): string
	return language
end
local function signal()
	for callback in listeners do
		local ok, err = pcall(callback, language)
		if not ok then
			warn("[Localization] " .. tostring(err))
		end
	end
end
function Text.setLocale(value: string)
	assert(value == "ru" or value == "en", "Unsupported interface language")
	if value ~= language then
		language = value
		signal()
	end
end
function Text.setPseudo(value: boolean)
	if value ~= pseudo then
		pseudo = value
		signal()
	end
end
function Text.changed(cb: (string) -> ()): () -> ()
	listeners[cb] = true
	return function()
		listeners[cb] = nil
	end
end
function Text.setTranslator(value: any)
	translator = value
end
local function native(key: string, args: any): string?
	if not translator then
		return nil
	end
	local ok, result = pcall(function()
		return translator:FormatByKey(key, args)
	end)
	return if ok and type(result) == "string" and result ~= "" then result else nil
end
function Text.text(key: string): string
	return pad(native(key, nil) or template(key))
end
function Text.number(value: number, digits: number?): string
	return Rules.number(language, value, digits)
end
function Text.money(value: number): string
	return Text.number(value) .. " " .. ruble
end

-- Older server receipts combine a raw integer with a separate currency
-- fragment. Keep invoice numbers, years and other format arguments verbatim.
local function receiptAmounts(body: string): string
	if not body:find(ruble, 1, true) then
		return body
	end
	return (
		body:gsub("()(%d%d%d%d+)(%s*" .. ruble .. ")", function(at, digits, suffix)
			local preceding = body:sub(at - 1, at - 1)
			if
				(at > 1 and not preceding:match("[%s+%-(=:]"))
				or digits:sub(1, 1) == "0"
				or #digits > 15
			then
				return digits .. suffix
			end
			return Text.number(tonumber(digits) :: number, 0) .. suffix
		end)
	)
end
local function calendarDate(date: any): string
	return if language == "ru"
		then string.format("%02d.%02d.%04d", date.Day, date.Month, date.Year)
		else string.format("%04d-%02d-%02d", date.Year, date.Month, date.Day)
end
function Text.utcDate(timestamp: number): string
	return calendarDate(DateTime.fromUnixTimestamp(timestamp):ToUniversalTime())
end
-- Format local calendar components without an online locale resource.
function Text.localDate(timestamp: number, withTime: boolean?): string
	local date = DateTime.fromUnixTimestamp(timestamp):ToLocalTime()
	local localDay = calendarDate(date)
	return if withTime
		then localDay .. string.format(" %02d:%02d", date.Hour, date.Minute)
		else localDay
end
function Text.clock(seconds: number): string
	return Rules.clock(seconds)
end
-- Only authored world data may be translated recursively. Player names,
-- callsigns and text supplied by players remain verbatim format arguments.
local worldArgument = {
	place = true,
	street = true,
	stop = true,
	route = true,
	destination = true,
	district = true,
	vehicle = true,
	station = true,
	category = true,
}
function Text.format(key: string, arguments: { [string]: any }): string
	local body = template(key)
	local translated = native(key, arguments)
	if translated then
		return pad(translated)
	end
	return pad((body:gsub("{([%w_]+)}", function(name)
		local value = arguments[name]
		if type(value) == "string" and worldArgument[name] then
			return Text.display(value)
		end
		if type(value) == "number" then
			return Text.number(value)
		end
		return if value == nil then "{" .. name .. "}" else tostring(value)
	end)))
end
function Text.distance(metres: number): string
	local m = math.max(0, metres)
	return if math.round(m) < 1000
		then Text.format(Keys.Metres, { value = Text.number(m, 0) })
		else Text.format(
			Keys.Kilometres,
			{ value = Text.number(m / 1000, if math.round(m / 100) % 10 == 0 then 0 else 1) }
		)
end
function Text.plural(value: number, noun: string): string
	local key = assert(Keys[noun .. Rules.form(language, value)], "Unknown count noun: " .. noun)
	return Text.number(value) .. " " .. Text.text(key)
end
function Text.message(key: string, args: { [string]: any }?): any
	Text.source(key)
	return { _key = key, args = args }
end
function Text.prepare()
	if not catalog then
		catalog = DisplayCatalog.new(Sources, English)
	end
end
function Text.pack(value: string): any
	if not catalog then
		Text.prepare()
	end
	return catalog.pack(value)
end
function Text.isMessage(value: any): boolean
	return type(value) == "table"
		and (type(value._key) == "string" or type(value._parts) == "table")
end
function Text.display(value: any): string
	if type(value) == "string" then
		value = unpad(value)
		local p = Text.pack(value)
		return if type(p) == "table" then Text.display(p) else value
	end
	if type(value) ~= "table" then
		return if value == nil then "" else tostring(value)
	end
	if value._parts then
		local out = {}
		for _, part in value._parts do
			table.insert(out, if type(part) == "string" then part else Text.display(part))
		end
		return receiptAmounts(table.concat(out))
	end
	if value.values then
		local args = {}
		for i, arg in value.values do
			args[i] = if type(arg) == "string" then Text.display(arg) else arg
		end
		return pad(receiptAmounts(string.format(template(value._key), table.unpack(args))))
	end
	local args = value.args
	if not args then
		return Text.text(value._key)
	end
	local localized = {}
	for k, arg in args do
		localized[k] = if Text.isMessage(arg) then Text.display(arg) else arg
	end
	return Text.format(value._key, localized)
end
return table.freeze(Text)
