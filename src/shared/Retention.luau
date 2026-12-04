--!strict
-- Daily streak and capped offline cash. Existing profiles omit these fields and still load.

local Retention = {}

Retention.DaySeconds = 86400
Retention.OfflineCapSeconds = 2 * 60 * 60
Retention.OfflineRate = 0.25
Retention.MinimumOfflineSeconds = 60

local STREAK_CASH = { 100, 250, 500, 1000, 2000, 3500, 5000 }

export type Memory = {
	lastSeen: number?,
	loginDay: number?,
	streak: number?,
}

export type Visit = {
	loginDay: number,
	streak: number,
	loginReward: number,
	offlineCash: number,
}

local function finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

local function dayIndex(now: number): number
	if not finite(now) or now < 0 then
		return 0
	end
	return math.floor(now / Retention.DaySeconds)
end

local function reward(streak: number, rebirths: number): number
	local index = math.clamp(math.floor(streak), 1, #STREAK_CASH)
	local base = STREAK_CASH[index]
	local scale = 1
	if finite(rebirths) and rebirths > 0 then
		scale += math.floor(rebirths)
	end
	return base * scale
end

local function offlineCash(now: number, lastSeen: number?, incomePerSecond: number): number
	if lastSeen == nil or not finite(lastSeen) or not finite(now) or now <= lastSeen then
		return 0
	end
	if not finite(incomePerSecond) or incomePerSecond <= 0 then
		return 0
	end
	local elapsed = now - lastSeen
	if elapsed < Retention.MinimumOfflineSeconds then
		return 0
	end
	if elapsed > Retention.OfflineCapSeconds then
		elapsed = Retention.OfflineCapSeconds
	end
	return math.floor(elapsed * incomePerSecond * Retention.OfflineRate)
end

function Retention.visit(now: number, memory: Memory, incomePerSecond: number, rebirths: number): Visit
	local today = dayIndex(now)
	local previousDay = memory.loginDay
	local previousStreak = if memory.streak ~= nil and memory.streak >= 1 then math.floor(memory.streak) else 0
	local streak = 1
	local loginReward = 0
	if previousDay == today and previousStreak >= 1 then
		streak = previousStreak
	else
		if previousDay ~= nil and previousDay == today - 1 and previousStreak >= 1 then
			streak = previousStreak + 1
		end
		loginReward = reward(streak, rebirths)
	end
	return {
		loginDay = today,
		streak = streak,
		loginReward = loginReward,
		offlineCash = offlineCash(now, memory.lastSeen, incomePerSecond),
	}
end

return Retention
