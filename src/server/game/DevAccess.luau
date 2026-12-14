--!strict
local Access = {}
Access.TestGameId = 10773543077
Access.DevUserIds = {} :: { number }

-- Pure policy kept testable without changing the running Experience.
function Access.check(
	studio: boolean,
	gameId: number,
	_userId: number?,
	studioTools: boolean?
): boolean
	return studio and studioTools ~= false and (gameId == 0 or gameId == Access.TestGameId)
end
function Access.allowed(userId: number?): boolean
	return Access.check(
		game:GetService("RunService"):IsStudio(),
		game.GameId,
		userId,
		script:GetAttribute("StudioToolsEnabled") ~= false
	)
end
function Access.canRegister(): boolean
	return Access.allowed(nil)
end
return Access
