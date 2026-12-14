--!strict
-- Server-observed eligibility for settling a stationary driver's replicated exit.
local Policy = {}
local function finite(n: any): boolean
	return type(n) == "number" and n == n and math.abs(n) < math.huge
end
local function eligible(s: any): boolean
	if
		s.Kind ~= "Personal"
		or s.Kernel ~= "ArcadeRaycastV1"
		or s.PlayerId ~= s.OwnerId
		or not finite(s.PlayerId)
		or s.PlayerId == 0
		or s.PlayerId % 1 ~= 0
		or not s.SameCharacter
		or not s.Alive
		or not s.Unseated
		or not s.SeatFree
		or not s.SameTransition
		or not s.RestAtExit
		or s.Reset ~= s.ExitReset
		or not finite(s.Speed)
		or s.Speed < 0
		or s.Speed > 2
		or not finite(s.Moved)
		or s.Moved > 1.5
		or not finite(s.Upright)
		or s.Upright < 0.95
		or not finite(s.Width)
		or s.Width <= 0
		or not finite(s.Length)
		or s.Length <= 0
	then
		return false
	end
	return true
end
local function inside(s: any): boolean
	local p = s.LocalPosition
	return typeof(p) == "Vector3"
		and finite(p.X)
		and finite(p.Y)
		and finite(p.Z)
		and math.abs(p.X) <= s.Width / 2 + 1
		and math.abs(p.Z) <= s.Length / 2 + 1
		and p.Y >= -2
		and p.Y <= 5.5
end
function Policy.shouldSettle(s: any): boolean
	return eligible(s) and inside(s)
end
function Policy.shouldPark(s: any): boolean
	return eligible(s)
		and s.ParkEligible == true
		and s.ServerOwned == true
		and finite(s.Grounded)
		and s.Grounded >= 2
		and s.Moved <= 0.25
		and typeof(s.LocalPosition) == "Vector3"
		and finite(s.LocalPosition.X)
		and finite(s.LocalPosition.Y)
		and finite(s.LocalPosition.Z)
		and not inside(s)
end
function Policy.exitFrame(frame: CFrame, width: number): CFrame
	return frame * CFrame.new(-math.max(8, width / 2 + 3), 2, 0)
end
return table.freeze(Policy)
