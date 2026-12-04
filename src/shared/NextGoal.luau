--!strict
-- The next machine the player can buy, in economy order. Pure so tests can lock the rule.

local NextGoal = {}

export type Goal = {
	id: string,
	displayName: string,
	cost: number,
	progress: number,
	remaining: number,
	affordable: boolean,
}

local function usableCost(value: any): number
	if typeof(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
		return 0
	end
	return value
end

function NextGoal.pick(upgrades: { any }, owned: { [string]: boolean }, cash: number): Goal?
	if typeof(cash) ~= "number" or cash ~= cash or cash < 0 or cash == math.huge then
		cash = 0
	end
	for _, upgrade in ipairs(upgrades) do
		local id = upgrade.id
		local name = upgrade.displayName
		if typeof(id) ~= "string" or typeof(name) ~= "string" or owned[id] == true then
			continue
		end
		local unlocked = true
		local requires = upgrade.requires
		if typeof(requires) == "table" then
			for _, requiredId in ipairs(requires) do
				if typeof(requiredId) == "string" and owned[requiredId] ~= true then
					unlocked = false
					break
				end
			end
		end
		if not unlocked then
			continue
		end
		local cost = usableCost(upgrade.cost)
		local progress = if cost <= 0 then 1 else math.clamp(cash / cost, 0, 1)
		return {
			id = id,
			displayName = name,
			cost = cost,
			progress = progress,
			remaining = math.max(0, cost - cash),
			affordable = cash >= cost,
		}
	end
	return nil
end

return NextGoal
