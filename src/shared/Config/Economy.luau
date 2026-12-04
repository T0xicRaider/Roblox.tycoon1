--!strict
-- Placeholder curve so the server can read a valid config.
-- The economy owner replaces this entire table. Keep the Contract.EconomyConfig shape.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Contract = require(ReplicatedStorage.Shared.Contract)

local config: Contract.EconomyConfig = {
	startingCash = 0,
	rebirth = {
		minimumOwnedDroppers = 6,
		baseCost = 1_000_000,
		costGrowth = 2.5,
		multiplierPerRebirth = 1,
	},
	upgrades = {
		{
			id = "dropper-1",
			displayName = "Starter Press",
			description = "Stamps a cheap bolt onto the belt.",
			kind = "dropper",
			cost = 0,
			requires = {},
			cashPerDrop = 1,
			dropInterval = 2,
		},
	},
}

return config
