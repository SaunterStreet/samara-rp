--!strict
-- Choice order and stage come from the active server task. A translated label
-- is presentation only. Keep stage in the token because a hold can change the
-- choices without increasing the task index.
local Choice = {}
function Choice.intent(taskId: string, step: number, stage: string, option: number): string
	return taskId .. "|" .. step .. "|#" .. stage .. ":" .. option
end
function Choice.resolve(token: string?, stage: string, options: { string }): string?
	if not token then
		return nil
	end
	if token:sub(1, 1) == "#" then
		local tag, index = token:match("^#(%w+):([1-9]%d*)$")
		local i = tonumber(index)
		return if tag == stage and i and i <= #options then options[i] else nil
	end
	-- Older clients sent the exact authored value.
	return if table.find(options, token) then token else nil
end
return table.freeze(Choice)
