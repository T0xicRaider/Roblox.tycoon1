-- Pure-logic checks. Run from the repo root: lune run tests/run.luau

local fs = require("@lune/fs")

local Format = require("../src/shared/Format")
local NextGoal = require("../src/shared/NextGoal")
local Profile = require("../src/shared/Profile")
local Retention = require("../src/shared/Retention")
local Layout = require("../src/shared/Config/Layout")

local failures = 0

local function check(condition: boolean, message: string)
	if not condition then
		failures += 1
		print("FAIL " .. message)
	end
end

local function near(actual: number, expected: number, epsilon: number): boolean
	return math.abs(actual - expected) <= epsilon
end

local function formatSpec()
	check(Format.compact(0) == "0", "0")
	check(Format.compact(8) == "8", "8")
	check(Format.compact(8.5) == "8.5", "8.5 got " .. Format.compact(8.5))
	check(Format.compact(999) == "999", "999")
	check(Format.compact(1000) == "1K", "1000 got " .. Format.compact(1000))
	check(Format.compact(1200) == "1.2K", "1200 got " .. Format.compact(1200))
	check(Format.compact(1500) == "1.5K", "1500")
	check(Format.compact(3_400_000) == "3.4M", "3.4M got " .. Format.compact(3_400_000))
	check(Format.compact(999_950) == "1M", "999950 got " .. Format.compact(999_950))
	check(Format.compact(-1500) == "-1.5K", "negative")
	check(Format.compact(0 / 0) == "0", "nan")
	check(Format.compact(math.huge) == "0", "inf")
	check(Format.multiplier(1) == "x1", "x1 got " .. Format.multiplier(1))
	check(Format.multiplier(1.5) == "x1.5", "x1.5")
	check(Format.multiplier(2) == "x2", "x2")
	check(Format.multiplier(math.huge) == "x1", "x inf")
end

local function profileSpec()
	local known = { press = true, belt = true }
	check(Profile.sanitize(nil, known) == nil, "nil raw")
	check(Profile.sanitize("nope", known) == nil, "string raw")

	local clean = Profile.sanitize({
		cash = 25,
		rebirths = 3.9,
		owned = { "press", "missing", "press", "belt" },
	}, known)
	check(clean ~= nil, "valid profile")
	if clean ~= nil then
		check(clean.cash == 25, "cash")
		check(clean.rebirths == 3, "rebirths floored")
		check(#clean.owned == 2, "owned count " .. tostring(#clean.owned))
		check(clean.owned[1] == "belt" and clean.owned[2] == "press", "owned sorted and unique")
	end

	local asMap = Profile.sanitize({
		cash = 0,
		rebirths = 0,
		owned = { press = true, belt = true, other = true },
	}, known)
	check(asMap ~= nil and asMap.owned[1] == "belt" and asMap.owned[2] == "press", "dictionary owned")

	check(Profile.sanitize({ cash = 0 / 0, rebirths = 0, owned = {} }, known) == nil, "nan cash")
	check(Profile.sanitize({ cash = -5, rebirths = 0, owned = {} }, known) == nil, "negative cash")
	check(Profile.sanitize({ cash = Profile.MaxCash + 1, rebirths = 0, owned = {} }, known) == nil, "huge cash")
	check(Profile.sanitize({ cash = 1, rebirths = -1, owned = {} }, known) == nil, "negative rebirths")
	check(Profile.sanitize({ cash = 1, rebirths = 0, owned = "press" }, known) == nil, "owned string")
	check(Profile.sanitize({ cash = 1, rebirths = 0 }, known) ~= nil, "missing owned")
end

local function parseEconomy(): { any }
	local text = fs.readFile("src/shared/Config/Economy.luau")
	local upgrades = {}
	local id: string? = nil
	local kind: string? = nil
	local multiplier: number? = nil
	local beltSpeed: number? = nil
	local function flush()
		if id ~= nil and kind ~= nil then
			table.insert(upgrades, {
				id = id,
				kind = kind,
				valueMultiplier = multiplier,
				beltSpeed = beltSpeed,
			})
		end
		id = nil
		kind = nil
		multiplier = nil
		beltSpeed = nil
	end
	for line in string.gmatch(text, "[^\n]+") do
		local foundId = string.match(line, 'id = "([^"]+)"')
		if foundId ~= nil then
			flush()
			id = foundId
		end
		local foundKind = string.match(line, 'kind = "([^"]+)"')
		if foundKind ~= nil then
			kind = foundKind
		end
		local foundMultiplier = string.match(line, "valueMultiplier = ([%d%.]+)")
		if foundMultiplier ~= nil then
			multiplier = tonumber(foundMultiplier)
		end
		local foundSpeed = string.match(line, "beltSpeed = ([%d%.]+)")
		if foundSpeed ~= nil then
			beltSpeed = tonumber(foundSpeed)
		end
	end
	flush()
	return upgrades
end

local function assertInside(result: any, label: string)
	local halfW = result.plotWidth / 2
	local halfD = result.plotDepth / 2
	local pad = result.padSize / 2
	for _, slot in ipairs(result.slots) do
		check(math.abs(slot.padX) + pad <= halfW - 1, label .. " pad x " .. slot.id)
		check(math.abs(slot.padZ) + pad <= halfD - 1, label .. " pad z " .. slot.id)
		check(math.abs(slot.machineX) <= halfW - 4, label .. " machine x " .. slot.id)
		check(math.abs(slot.machineZ) <= halfD - 4, label .. " machine z " .. slot.id)
		local dist = math.sqrt((slot.padX - slot.machineX) ^ 2 + (slot.padZ - slot.machineZ) ^ 2)
		check(dist >= 4 and dist <= 16, label .. " button distance " .. slot.id .. " " .. string.format("%.2f", dist))
	end
	local gap = result.padSize
	for index, slot in ipairs(result.slots) do
		for otherIndex = index + 1, #result.slots do
			local other = result.slots[otherIndex]
			local separated = math.abs(slot.padX - other.padX) >= gap or math.abs(slot.padZ - other.padZ) >= gap
			check(separated, label .. " overlap " .. slot.id .. " / " .. other.id)
		end
	end
end

local function layoutSpec()
	local empty = Layout.compute({})
	check(empty.plotDepth > 0 and empty.beltLength > 0, "empty plot still has a belt")
	check(empty.collectorFrontZ > empty.beltStartZ, "collector is past the belt start")

	local upgrades = parseEconomy()
	check(#upgrades >= 40, "parsed economy " .. tostring(#upgrades))
	local droppers = 0
	local upgraders = 0
	for _, upgrade in ipairs(upgrades) do
		if upgrade.kind == "dropper" then
			droppers += 1
		elseif upgrade.kind == "upgrader" then
			upgraders += 1
		end
	end

	local result = Layout.compute(upgrades)
	check(#result.slots == #upgrades, "one slot per upgrade")
	local ids: { [string]: boolean } = {}
	for _, slot in ipairs(result.slots) do
		check(ids[slot.id] ~= true, "duplicate " .. slot.id)
		ids[slot.id] = true
	end
	local previousSpeed = 16
	local beltCount = 0
	for _, upgrade in ipairs(upgrades) do
		if upgrade.kind == "belt" then
			beltCount += 1
			local speed = upgrade.beltSpeed
			check(typeof(speed) == "number" and speed > previousSpeed, "belt faster than the line before it")
			if typeof(speed) == "number" then
				previousSpeed = speed
			end
		end
	end
	check(beltCount == 4, "four belts")

	check(#result.gates == upgraders, "one gate per upgrader")
	local previousZ = -math.huge
	for _, gate in ipairs(result.gates) do
		check(gate.z > result.beltStartZ and gate.z < result.collectorFrontZ, "gate on the belt " .. gate.id)
		check(gate.z >= previousZ, "gates sorted")
		previousZ = gate.z
	end
	assertInside(result, "economy")

	local travelAt16 = result.beltReferenceLength / 16
	check(near(travelAt16, 8.5, 0.05), "reference travel " .. tostring(travelAt16))

	local baseplate = Layout.baseplateSize(6, result)
	local span = 6 * result.plotWidth + 5 * result.plotGap
	check(baseplate >= span + 200, "baseplate has side room")
	check(baseplate >= result.plotDepth + 200, "baseplate has depth room")

	local opener = result.slots[1]
	local stand = math.sqrt((result.arrivalX - opener.padX) ^ 2 + (result.arrivalZ - opener.padZ) ^ 2)
	check(stand > result.padSize + 2, "spawn is not standing on the first button")
	check(result.arrivalZ < opener.padZ, "spawn is toward the entrance")
	check(#result.guide == 4, "guide tiles")

	local covered = true
	for index = 1, #result.zones - 1 do
		if math.abs(result.zones[index].z1 - result.zones[index + 1].z0) > 0.001 then
			covered = false
		end
	end
	check(covered, "zone bands meet")
	check(result.zones[1].z0 < result.claimZ, "first band includes the entrance")

	local synthetic = {}
	for index = 1, 80 do
		table.insert(synthetic, { id = "d" .. tostring(index), kind = "dropper" })
	end
	for index = 1, 8 do
		table.insert(synthetic, {
			id = "floor" .. tostring(index),
			kind = "floor",
		})
		table.insert(synthetic, {
			id = "up" .. tostring(index),
			kind = "upgrader",
			valueMultiplier = 1.5,
		})
	end
	table.insert(synthetic, { id = "collector", kind = "collector" })
	local grown = Layout.compute(synthetic)
	check(#grown.slots == #synthetic, "stress slot count")
	assertInside(grown, "stress")
	check(Layout.baseplateSize(6, grown) >= grown.plotDepth, "stress baseplate")

	local duplicated = Layout.compute({
		{ id = "a", kind = "dropper" },
		{ id = "a", kind = "belt" },
		{ id = "b", kind = "dropper" },
	})
	check(#duplicated.slots == 2, "duplicate ids are ignored")

	print(
		string.format(
			"layout plots %.0f wide, %.0f deep, gap %.0f, belt %.0f, baseplate %.0f",
			result.plotWidth,
			result.plotDepth,
			result.plotGap,
			result.beltLength,
			baseplate
		)
	)
end

local function nextGoalSpec()
	local upgrades = {
		{ id = "a", displayName = "Alpha", cost = 0, requires = {} },
		{ id = "b", displayName = "Beta", cost = 100, requires = { "a" } },
		{ id = "c", displayName = "Gamma", cost = 50, requires = { "b" } },
	}
	local first = NextGoal.pick(upgrades, {}, 0)
	check(first ~= nil and first.id == "a" and first.affordable and first.progress == 1, "free first goal")
	local second = NextGoal.pick(upgrades, { a = true }, 40)
	check(second ~= nil and second.id == "b" and not second.affordable, "locked to the next requirement")
	if second ~= nil then
		check(math.abs(second.progress - 0.4) < 0.001, "progress is cash over cost")
		check(second.remaining == 60, "remaining cash")
	end
	local skipped = NextGoal.pick(upgrades, { a = true }, 100)
	check(skipped ~= nil and skipped.id == "b" and skipped.affordable, "does not skip to a later cheaper machine")
	check(NextGoal.pick(upgrades, { a = true, b = true, c = true }, 0) == nil, "no goal when the bay is complete")
end

local function retentionSpec()
	local day = Retention.DaySeconds
	local first = Retention.visit(day * 20 + 100, {}, 4, 0)
	check(first.streak == 1 and first.loginReward == 100 and first.offlineCash == 0, "first login is day 1")
	local same = Retention.visit(day * 20 + 500, {
		loginDay = first.loginDay,
		streak = first.streak,
		lastSeen = day * 20 + 100,
	}, 4, 0)
	check(same.streak == 1 and same.loginReward == 0, "same day does not pay again")
	check(same.offlineCash == math.floor(400 * 4 * 0.25), "offline pays a quarter of income")
	local brief = Retention.visit(day * 20 + 130, {
		loginDay = first.loginDay,
		streak = 1,
		lastSeen = day * 20 + 100,
	}, 4, 0)
	check(brief.offlineCash == 0, "under a minute away pays nothing")
	local nextDay = Retention.visit(day * 21, { loginDay = first.loginDay, streak = 1 }, 0, 2)
	check(nextDay.streak == 2 and nextDay.loginReward == 250 * 3, "next day continues the streak")
	local skipped = Retention.visit(day * 23, { loginDay = first.loginDay, streak = 4 }, 0, 0)
	check(skipped.streak == 1 and skipped.loginReward == 100, "a missed day resets the streak")
	local capped = Retention.visit(day * 21, {
		loginDay = day * 21 / day,
		streak = 1,
		lastSeen = 0,
	}, 10, 0)
	check(capped.offlineCash == math.floor(Retention.OfflineCapSeconds * 10 * 0.25), "offline is capped at two hours")
	local oldProfile = Profile.sanitize({ cash = 40, rebirths = 1, owned = { "press" } }, { press = true })
	check(oldProfile ~= nil and oldProfile.cash == 40 and oldProfile.rebirths == 1, "old profile still loads")
end

formatSpec()
profileSpec()
layoutSpec()
nextGoalSpec()
retentionSpec()

if failures > 0 then
	error(tostring(failures) .. " check(s) failed")
end
print("all checks passed")
