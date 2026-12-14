--!strict
-- Per-model feel. Dealer figures stay realistic; these are the game-scale limits each
-- body actually reaches, so a pricier car is visibly quicker on the same streets.
local Tuning = {}
export type Entry = { SpeedKmh: number, Acceleration: number }
local byId: { [string]: Entry } = {
	volna = { SpeedKmh = 68, Acceleration = 16 },
	yantar = { SpeedKmh = 72, Acceleration = 17 },
	volna_sedan = { SpeedKmh = 78, Acceleration = 18.5 },
	bereg = { SpeedKmh = 76, Acceleration = 18 },
	granit = { SpeedKmh = 83, Acceleration = 20 },
	terek = { SpeedKmh = 79, Acceleration = 18.5 },
	taiga = { SpeedKmh = 74, Acceleration = 17 },
	kurgan = { SpeedKmh = 72, Acceleration = 16.5 },
	ladoga = { SpeedKmh = 90, Acceleration = 21 },
	strizh = { SpeedKmh = 100, Acceleration = 23 },
}
function Tuning.get(id: any): Entry?
	return if type(id) == "string" then byId[id] else nil
end
-- Returns the shared definition with this model's speed, acceleration and the engine
-- power needed to hold that speed against drag. Unknown ids keep the base car.
function Tuning.apply(config: any, id: any): any
	local entry = Tuning.get(id)
	if not entry then
		return config
	end
	local tuned = table.clone(config)
	tuned.ForwardSpeed = entry.SpeedKmh / 1.008
	tuned.Acceleration = entry.Acceleration
	tuned.EnginePower = config.EnginePower
		* (entry.Acceleration / config.Acceleration)
		* math.max(1, tuned.ForwardSpeed / config.ForwardSpeed) ^ 2
	return table.freeze(tuned)
end
return table.freeze(Tuning)
