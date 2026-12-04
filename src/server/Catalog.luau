--!strict

local Contract = require(game:GetService("ReplicatedStorage").Shared.Contract)

local economy: Contract.EconomyConfig? = nil
local list: { Contract.UpgradeConfig } = {}
local byId: { [string]: Contract.UpgradeConfig } = {}

local Catalog = {}

function Catalog.init(config: Contract.EconomyConfig)
	economy = config
	table.clear(list)
	table.clear(byId)
	for _, upgrade in ipairs(config.upgrades) do
		if byId[upgrade.id] == nil then
			byId[upgrade.id] = upgrade
			table.insert(list, upgrade)
		end
	end
end

local function config(): Contract.EconomyConfig
	local current = economy
	if current == nil then
		error("Catalog.init was not called")
	end
	return current
end

function Catalog.config(): Contract.EconomyConfig
	return config()
end

function Catalog.list(): { Contract.UpgradeConfig }
	return list
end

function Catalog.get(id: string): Contract.UpgradeConfig?
	return byId[id]
end

function Catalog.startingCash(): number
	return config().startingCash
end

function Catalog.rebirth(): Contract.RebirthConfig
	return config().rebirth
end

return Catalog
