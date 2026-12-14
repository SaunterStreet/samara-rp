--!strict
-- One-finger driving: staying still holds the pedal; a sideways slide steers.
-- Dedicated steering buttons take ownership as soon as the other thumb lands.
local PedalDrag = {}
function PedalDrag.create(dispatch: any)
	local finger: InputObject? = nil
	local origin, turn = 0, 0
	local icon: GuiObject? = nil
	local rotation = 0
	local function steer(nextTurn: number)
		if turn == nextTurn or not finger then
			return
		end
		if turn ~= 0 then
			dispatch(
				if turn < 0 then "PrototypeLeft" else "PrototypeRight",
				Enum.UserInputState.End,
				finger
			)
		end
		turn = nextTurn
		if turn ~= 0 then
			dispatch(
				if turn < 0 then "PrototypeLeft" else "PrototypeRight",
				Enum.UserInputState.Begin,
				finger
			)
		end
		if icon then
			icon.Rotation = rotation + turn * 24
		end
	end
	local function finish(input: InputObject?)
		if input and input ~= finger then
			return
		end
		steer(0)
		finger, icon = nil, nil
	end
	return {
		begin = function(input: InputObject, drawing: GuiObject)
			if finger or input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			finger, origin, icon, rotation = input, input.Position.X, drawing, drawing.Rotation
		end,
		move = function(input: InputObject)
			if input ~= finger then
				return
			end
			local dx = input.Position.X - origin
			if math.abs(dx) >= 14 then
				steer(math.sign(dx))
			elseif math.abs(dx) <= 7 or math.sign(dx) ~= turn then
				steer(0)
			end
		end,
		finish = finish,
	}
end
return PedalDrag
