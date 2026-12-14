--!strict

-- Bounds adapter for the isolated Stage B driving scene. The production city
-- and its game locations remain unchanged until Stage G is approved.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local original = require(script.Parent.CityV2LegacyLayout)
local config = require(ReplicatedStorage:WaitForChild("CityV2Config"))
local preview = table.clone(original)
preview.Min = { config.bounds[1], config.bounds[2] }
preview.Max = { config.bounds[3], config.bounds[4] }
return preview
