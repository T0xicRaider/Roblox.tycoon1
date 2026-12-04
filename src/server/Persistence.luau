--!strict
-- Cash, rebirths, and owned upgrade ids. Plot claims are not saved.
-- A short session lock stops two servers writing the same profile.
-- If a load fails, the caller must not save, so a bad read cannot wipe the key.

local DataStoreService = game:GetService("DataStoreService")

local Profile = require(game:GetService("ReplicatedStorage").Shared.Profile)

local STORE_NAME = "Foundry_v1"
local LOCK_SECONDS = 120
local ATTEMPT_DELAYS = { 0.4, 0.8, 1.6, 2.4 }

export type LoadResult = {
	status: "loaded" | "new" | "corrupt" | "unavailable",
	locked: boolean,
	reason: string?,
	cash: number?,
	rebirths: number?,
	owned: { string }?,
	loginDay: number?,
	streak: number?,
	lastSeen: number?,
}

local Persistence = {}

local store: DataStore? = nil
local knownIds: { [string]: boolean } = {}
local jobId = "studio"

local function key(userId: number): string
	return "u_" .. tostring(userId)
end

local function whole(value: any, maxValue: number): number?
	if typeof(value) ~= "number" or value ~= value or value < 1 or value > maxValue then
		return nil
	end
	return math.floor(value)
end

local function metaFrom(record: { [string]: any }): { loginDay: number?, streak: number?, lastSeen: number? }
	return {
		loginDay = whole(record.loginDay, 100_000),
		streak = whole(record.streak, 10_000),
		lastSeen = whole(record.lastSeen, 10_000_000_000),
	}
end

local function unavailable(reason: string): LoadResult
	return {
		status = "unavailable",
		locked = false,
		reason = reason,
	}
end

function Persistence.start(ids: { [string]: boolean })
	knownIds = ids
	local current = game.JobId
	if typeof(current) == "string" and current ~= "" then
		jobId = current
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok and result ~= nil then
		store = result
	else
		store = nil
		warn("[Foundry] DataStore is unavailable. Progress will not be saved.")
	end
end

local function attemptLoad(userId: number): LoadResult?
	local dataStore = store
	if dataStore == nil then
		return unavailable("no store")
	end
	local outcome: LoadResult? = nil
	local ok = pcall(function()
		dataStore:UpdateAsync(key(userId), function(old)
			if old ~= nil and typeof(old) ~= "table" then
				outcome = { status = "corrupt", locked = false, reason = "record" }
				return nil
			end
			local record: { [string]: any } = if typeof(old) == "table" then old else {}
			local version = record.v
			if typeof(version) == "number" and version > 1 then
				outcome = { status = "corrupt", locked = false, reason = "version" }
				return nil
			end
			local lock = record.lock
			local lockAt = record.lockAt
			if
				typeof(lock) == "string"
				and lock ~= jobId
				and typeof(lockAt) == "number"
				and os.time() - lockAt < LOCK_SECONDS
			then
				outcome = unavailable("locked")
				return nil
			end
			local now = os.time()
			if record.cash == nil and record.rebirths == nil and record.owned == nil then
				outcome = { status = "new", locked = true }
				return {
					v = 1,
					lock = jobId,
					lockAt = now,
				}
			end
			local cleaned = Profile.sanitize(record, knownIds)
			if cleaned == nil then
				outcome = { status = "corrupt", locked = false, reason = "profile" }
				return nil
			end
			local meta = metaFrom(record)
			outcome = {
				status = "loaded",
				locked = true,
				cash = cleaned.cash,
				rebirths = cleaned.rebirths,
				owned = cleaned.owned,
				loginDay = meta.loginDay,
				streak = meta.streak,
				lastSeen = meta.lastSeen,
			}
			return {
				v = 1,
				cash = cleaned.cash,
				rebirths = cleaned.rebirths,
				owned = cleaned.owned,
				loginDay = record.loginDay,
				streak = record.streak,
				lastSeen = record.lastSeen,
				lock = jobId,
				lockAt = now,
			}
		end)
	end)
	if not ok then
		return nil
	end
	return outcome
end

function Persistence.load(userId: number): LoadResult
	if store == nil then
		return unavailable("no store")
	end
	local last = unavailable("failed")
	for index, delay in ipairs(ATTEMPT_DELAYS) do
		local result = attemptLoad(userId)
		if result == nil then
			last = unavailable("request")
		else
			last = result
			if result.status ~= "unavailable" then
				return result
			end
		end
		if index < #ATTEMPT_DELAYS then
			task.wait(delay)
		end
	end
	return last
end

function Persistence.commit(userId: number, data: Profile.Data, clearLock: boolean): boolean
	local dataStore = store
	if dataStore == nil then
		return false
	end
	local ownedCopy = table.clone(data.owned)
	for index, delay in ipairs(ATTEMPT_DELAYS) do
		local accepted = false
		local ok = pcall(function()
			dataStore:UpdateAsync(key(userId), function(old)
				accepted = false
				if old ~= nil and typeof(old) ~= "table" then
					return nil
				end
				local record: { [string]: any } = if typeof(old) == "table" then old else {}
				local lock = record.lock
				if typeof(lock) == "string" and lock ~= jobId then
					return nil
				end
				accepted = true
				return {
					v = 1,
					cash = data.cash,
					rebirths = data.rebirths,
					owned = ownedCopy,
					loginDay = data.loginDay,
					streak = data.streak,
					lastSeen = data.lastSeen,
					lock = if clearLock then nil else jobId,
					lockAt = if clearLock then nil else os.time(),
				}
			end)
		end)
		if ok and accepted then
			return true
		end
		if index < #ATTEMPT_DELAYS then
			task.wait(delay)
		end
	end
	return false
end

function Persistence.touch(userId: number): boolean
	local dataStore = store
	if dataStore == nil then
		return false
	end
	local accepted = false
	local ok = pcall(function()
		dataStore:UpdateAsync(key(userId), function(old)
			accepted = false
			if typeof(old) ~= "table" or old.lock ~= jobId then
				return nil
			end
			accepted = true
			return {
				v = if typeof(old.v) == "number" then old.v else 1,
				cash = old.cash,
				rebirths = old.rebirths,
				owned = old.owned,
				loginDay = old.loginDay,
				streak = old.streak,
				lastSeen = os.time(),
				lock = jobId,
				lockAt = os.time(),
			}
		end)
	end)
	return ok and accepted
end

function Persistence.release(userId: number)
	local dataStore = store
	if dataStore == nil then
		return
	end
	pcall(function()
		dataStore:UpdateAsync(key(userId), function(old)
			if typeof(old) ~= "table" or old.lock ~= jobId then
				return nil
			end
			-- Keep lastSeen. This runs when the player leaves before the visit
			-- bonus is applied, and stamping now would erase the offline window.
			return {
				v = if typeof(old.v) == "number" then old.v else 1,
				cash = old.cash,
				rebirths = old.rebirths,
				owned = old.owned,
				loginDay = old.loginDay,
				streak = old.streak,
				lastSeen = old.lastSeen,
				lock = nil,
				lockAt = nil,
			}
		end)
	end)
end

return Persistence
