--!strict
return function(current: any, L10n: any): (string, { string }, string?, number)
	if
		current.stage == "Drive"
		and current.stops
		and current.stops[current.stop]
		and current.stops[current.stop].Title
	then
		return L10n.format("Text.b9205bac5e6d", { stop = current.stops[current.stop].Title }),
			{},
			nil,
			0
	elseif current.stage == "Load" then
		local index = math.min(current.loaded + 1, 3)
		local parcel = current.plan.Stops[index].Parcel
		return string.format(
			L10n.source("Text.4d7fe9b6df25"),
			index,
			parcel or L10n.source("Text.4b8b3b4a38c6")
		),
			{
				L10n.source("Text.ea8f0abef48d"),
				L10n.source("Text.9dd8c5a1e9a9"),
				L10n.source("Text.e14ee5296e47"),
			},
			parcel,
			2
	elseif current.stage == "Carry" then
		local parcel = current.plan.Stops[current.stop].Parcel
		return L10n.source("Text.ec84253d37d9"), { parcel }, parcel, 2
	elseif current.stage == "Board" then
		local choice = L10n.source("Text.271f3038febe")
		local dwell = if current.stops then current.stops[current.stop].Dwell else 8
		return L10n.source("Text.04c50a0293f3"), { choice }, choice, dwell
	end
	local labels = {
		Take = {
			L10n.source("Text.ba0b05612842"),
			{ L10n.source("Text.e43d9903843f") },
			L10n.source("Text.e43d9903843f"),
			2,
		},
		Attach = {
			L10n.source("Text.280152e9b999"),
			{ L10n.source("Text.209e33c4e39c") },
			L10n.source("Text.209e33c4e39c"),
			2,
		},
		Lift = {
			L10n.source("Text.c29ad035f44e"),
			{ L10n.source("Text.2cc8e8bdf7e6") },
			L10n.source("Text.2cc8e8bdf7e6"),
			4,
		},
		Drop = {
			L10n.source("Text.ce254ff367b4"),
			{ L10n.source("Text.e379f89cc144") },
			L10n.source("Text.e379f89cc144"),
			2,
		},
		Unload = {
			L10n.source("Text.441a207a83b8"),
			{ L10n.source("Text.0dea878a9985") },
			L10n.source("Text.0dea878a9985"),
			4,
		},
		Return = {
			L10n.source("Text.e65e965c21ae"),
			{ L10n.source("Text.10b5ab7c2f36") },
			L10n.source("Text.10b5ab7c2f36"),
			2,
		},
		StopReady = {
			L10n.source("Text.b43edf367ee4"),
			{ L10n.source("Text.5791e3b38f75") },
			L10n.source("Text.5791e3b38f75"),
			0,
		},
	}
	local value = labels[current.stage]
	if not value then
		return L10n.source("Text.945abf68602c"), {}, nil, 0
	end
	return value[1], value[2], value[3], value[4]
end
