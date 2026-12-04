--!strict
-- Saved-profile shape. Persistence is the only writer; this module only accepts or rejects a payload.

local Profile = {}

Profile.MaxCash = 1e15
Profile.MaxRebirths = 10000

export type Data = {
	cash: number,
	rebirths: number,
	owned: { string },
	loginDay: number?,
	streak: number?,
	lastSeen: number?,
}

local function finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

local function addId(owned: { string }, seen: { [string]: boolean }, knownIds: { [string]: boolean }, id: any)
	if typeof(id) ~= "string" or knownIds[id] ~= true or seen[id] == true then
		return
	end
	seen[id] = true
	table.insert(owned, id)
end

function Profile.sanitize(raw: any, knownIds: { [string]: boolean }): Data?
	if typeof(raw) ~= "table" then
		return nil
	end

	local cash = raw.cash
	local rebirths = raw.rebirths
	if typeof(cash) ~= "number" or not finite(cash) or cash < 0 or cash > Profile.MaxCash then
		return nil
	end
	if typeof(rebirths) ~= "number" or not finite(rebirths) or rebirths < 0 or rebirths > Profile.MaxRebirths then
		return nil
	end

	local owned: { string } = {}
	local seen: { [string]: boolean } = {}
	local rawOwned = raw.owned
	if rawOwned == nil then
		rawOwned = {}
	end
	if typeof(rawOwned) ~= "table" then
		return nil
	end
	for key, value in rawOwned do
		if value == true then
			addId(owned, seen, knownIds, key)
		else
			addId(owned, seen, knownIds, value)
		end
	end
	table.sort(owned)

	return {
		cash = cash,
		rebirths = math.floor(rebirths),
		owned = owned,
	}
end

return Profile
