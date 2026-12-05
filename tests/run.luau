-- Pure-logic checks. Run from the repo root: lune run tests/run.luau

local fs = require("@lune/fs")

local Format = require("../src/shared/Format")
local NextGoal = require("../src/shared/NextGoal")
local Profile = require("../src/shared/Profile")
local PurchaseNotice = require("../src/shared/PurchaseNotice")
local RebirthProgress = require("../src/shared/RebirthProgress")
local Retention = require("../src/shared/Retention")
local DropModels = require("../src/shared/Config/DropModels")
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

	local retired = Profile.sanitize({
		cash = 40,
		rebirths = 1,
		owned = { "press", "ingot-collector", "belt", "ingot-collector" },
	}, known)
	check(retired ~= nil, "retired collector still loads")
	if retired ~= nil then
		check(retired.cash == 1540, "collector cost is refunded once " .. tostring(retired.cash))
		check(retired.rebirths == 1, "rebirths kept")
		check(#retired.owned == 2, "retired id is dropped")
		check(retired.owned[1] == "belt" and retired.owned[2] == "press", "other machines stay")
	end
	local retiredMap = Profile.sanitize({
		cash = Profile.MaxCash - 100,
		rebirths = 0,
		owned = { ["ingot-collector"] = true },
	}, known)
	check(retiredMap ~= nil and retiredMap.cash == Profile.MaxCash, "refund stops at the cash cap")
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
		check(dist >= 4 and dist <= 8, label .. " button distance " .. slot.id .. " " .. string.format("%.2f", dist))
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

local function flatDistance(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

local function rangesOverlap(a0: number, a1: number, b0: number, b1: number): boolean
	return a0 < b1 and b0 < a1
end

local function segmentHitsAabb(
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number
): boolean
	local dx = x1 - x0
	local dz = z1 - z0
	local tMin = 0
	local tMax = 1
	local function clip(p: number, q: number): boolean
		if math.abs(p) < 1e-8 then
			return q >= 0
		end
		local t = q / p
		if p < 0 then
			if t > tMax then
				return false
			end
			if t > tMin then
				tMin = t
			end
		else
			if t < tMin then
				return false
			end
			if t < tMax then
				tMax = t
			end
		end
		return true
	end
	if not clip(-dx, x0 - minX) then
		return false
	end
	if not clip(dx, maxX - x0) then
		return false
	end
	if not clip(-dz, z0 - minZ) then
		return false
	end
	if not clip(dz, maxZ - z0) then
		return false
	end
	return tMin <= tMax
end

-- Each pad has to read as the button for one machine: close to that machine,
-- closer to it than to any other, and off the belt, the chutes, and the droppers.
local function padsSitBesideWhatTheyBuy(result: any)
	local padHalf = result.padSize / 2
	local dropperHalf = 1.65
	local chuteHalf = 0.6
	local spanMin: { [number]: number } = {}
	local maxDropperZ = -math.huge
	for _, slot in ipairs(result.slots) do
		local own = flatDistance(slot.padX, slot.padZ, slot.machineX, slot.machineZ)
		check(own <= 8, "pad beside its machine " .. slot.id .. " " .. string.format("%.2f", own))
		local anchorX = slot.machineX
		local anchorZ = slot.machineZ
		if slot.kind == "belt" then
			anchorX = result.beltX
			anchorZ = slot.padZ
			check(slot.padX > result.beltHalfWidth, "belt pad is on the open side " .. slot.id)
		elseif slot.kind == "upgrader" then
			anchorX = result.beltX
			anchorZ = if slot.gateZ ~= nil then slot.gateZ else slot.padZ
			check(slot.padX < -result.beltHalfWidth, "furnace pad is beside the arch " .. slot.id)
		elseif slot.kind == "collector" then
			anchorX = result.beltX
			anchorZ = result.collectorCenterZ
			check(slot.padX < -result.beltHalfWidth, "collector pad is beside the collector " .. slot.id)
		elseif slot.kind == "dropper" then
			local onLeft = slot.machineX < result.beltX
			if onLeft then
				check(
					slot.padX < slot.machineX and slot.machineX < result.beltX,
					"dropper pad is outside its press " .. slot.id
				)
			else
				check(
					slot.padX > slot.machineX and slot.machineX > result.beltX,
					"dropper pad is outside its press " .. slot.id
				)
			end
			if slot.machineZ > maxDropperZ then
				maxDropperZ = slot.machineZ
			end
			local edge = spanMin[slot.zone]
			if edge == nil or slot.machineZ < edge then
				spanMin[slot.zone] = slot.machineZ
			end
		elseif slot.kind == "floor" then
			check(slot.padX < -30, "floor pad is at the outer edge " .. slot.id)
		end
		local bought = flatDistance(slot.padX, slot.padZ, anchorX, anchorZ)
		check(bought <= 12, "pad near the thing it buys " .. slot.id .. " " .. string.format("%.2f", bought))
		for _, other in ipairs(result.slots) do
			if other.id ~= slot.id then
				local away = flatDistance(slot.padX, slot.padZ, other.machineX, other.machineZ)
				check(own + 1 <= away, slot.id .. " pad is nearer " .. other.id)
			end
		end
		local beltCenterZ = (result.beltStartZ + result.collectorFrontZ) / 2
		local beltHalfZ = (result.collectorFrontZ - result.beltStartZ) / 2 + 1
		local onBelt = rangesOverlap(
			slot.padX - padHalf,
			slot.padX + padHalf,
			result.beltX - result.beltHalfWidth - 1,
			result.beltX + result.beltHalfWidth + 1
		) and rangesOverlap(
			slot.padZ - padHalf,
			slot.padZ + padHalf,
			beltCenterZ - beltHalfZ,
			beltCenterZ + beltHalfZ
		)
		check(not onBelt, "pad clear of the belt " .. slot.id)
		local onCollector = rangesOverlap(
			slot.padX - padHalf,
			slot.padX + padHalf,
			result.beltX - 4.5,
			result.beltX + 4.5
		) and rangesOverlap(
			slot.padZ - padHalf,
			slot.padZ + padHalf,
			result.collectorCenterZ - 3.5,
			result.collectorCenterZ + 3.5
		)
		check(not onCollector, "pad clear of the collector " .. slot.id)
		local onClaim = rangesOverlap(
			slot.padX - padHalf,
			slot.padX + padHalf,
			result.claimX - result.claimSizeX / 2,
			result.claimX + result.claimSizeX / 2
		) and rangesOverlap(
			slot.padZ - padHalf,
			slot.padZ + padHalf,
			result.claimZ - result.claimSizeZ / 2,
			result.claimZ + result.claimSizeZ / 2
		)
		check(not onClaim, "pad clear of the claim pad " .. slot.id)
	end

	for _, slot in ipairs(result.slots) do
		if slot.kind == "floor" then
			local edge = spanMin[slot.zone]
			if edge ~= nil then
				check(math.abs(slot.padZ - edge) <= 0.05, "floor pad at the front of its wing " .. slot.id)
				check(math.abs(slot.machineZ - edge) <= 0.05, "floor gate at the front of its wing " .. slot.id)
			end
		end
	end

	local minGate = math.huge
	for _, gate in ipairs(result.gates) do
		if gate.z < minGate then
			minGate = gate.z
		end
	end
	if minGate < math.huge and maxDropperZ > -math.huge then
		check(minGate > maxDropperZ, "furnaces stay downstream of the droppers")
	end

	for _, dropper in ipairs(result.slots) do
		if
			dropper.kind ~= "dropper"
			or dropper.mouthX == nil
			or dropper.lipX == nil
			or dropper.mouthZ == nil
			or dropper.lipZ == nil
		then
			continue
		end
		check(math.abs(dropper.lipX - result.beltX) <= result.beltHalfWidth, "chute lands on the belt " .. dropper.id)
		local bodyHits = rangesOverlap(
			dropper.padX - padHalf,
			dropper.padX + padHalf,
			dropper.machineX - dropperHalf,
			dropper.machineX + dropperHalf
		) and rangesOverlap(
			dropper.padZ - padHalf,
			dropper.padZ + padHalf,
			dropper.machineZ - dropperHalf,
			dropper.machineZ + dropperHalf
		)
		check(not bodyHits, "pad clear of its press " .. dropper.id)
		for _, slot in ipairs(result.slots) do
			local hits = segmentHitsAabb(
				dropper.mouthX,
				dropper.mouthZ,
				dropper.lipX,
				dropper.lipZ,
				slot.padX - padHalf - chuteHalf,
				slot.padX + padHalf + chuteHalf,
				slot.padZ - padHalf - chuteHalf,
				slot.padZ + padHalf + chuteHalf
			)
			check(not hits, "chute clear of pad " .. dropper.id .. " / " .. slot.id)
			if slot.kind == "dropper" then
				local blocked = rangesOverlap(
					slot.padX - padHalf,
					slot.padX + padHalf,
					dropper.machineX - dropperHalf,
					dropper.machineX + dropperHalf
				) and rangesOverlap(
					slot.padZ - padHalf,
					slot.padZ + padHalf,
					dropper.machineZ - dropperHalf,
					dropper.machineZ + dropperHalf
				)
				check(not blocked, "pad clear of press " .. slot.id .. " / " .. dropper.id)
			end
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
	local floorBottom = result.floorCenterY - Layout.floorThickness / 2
	check(floorBottom == Layout.baseplateTop, "floor bottom sits on the baseplate")
	check(result.floorTop == floorBottom + Layout.floorThickness, "floor top is one slab above the baseplate")
	local claimBottom = result.claimCenterY - result.padHeight / 2
	check(claimBottom >= result.floorTop, "claim pad sits on the floor")
	check(claimBottom > Layout.baseplateTop, "claim pad is above the baseplate")
	check(result.claimCenterY == result.claimCenterY and result.claimCenterY < math.huge, "claim height is finite")
	local origins = Layout.plotOrigins(6, result)
	local spawns = Layout.spawnPoints(6, result)
	check(#origins == 6 and #spawns == 6, "one approach spawn per bay")
	for index, origin in ipairs(origins) do
		local spawn = spawns[index]
		check(spawn ~= nil and math.abs(spawn.x - origin) < 0.001, "spawn faces bay " .. tostring(index))
		if spawn ~= nil then
			check(spawn.z < result.claimZ, "spawn is in front of the claim")
			check(spawn.y - Layout.spawnThickness / 2 >= result.floorTop - 0.001, "spawn rests on the ground")
		end
	end
	local centerlineHasBay = false
	for _, origin in ipairs(origins) do
		if math.abs(origin) < 40 then
			centerlineHasBay = true
		end
	end
	check(not centerlineHasBay, "the plaza centerline is the gap, not a bay")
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
	local previousSide = 0
	local alternating = 0
	for _, slot in ipairs(result.slots) do
		if slot.kind == "dropper" then
			local side = if slot.machineX < result.beltX then -1 else 1
			if previousSide ~= 0 then
				check(side == -previousSide, "droppers alternate sides " .. slot.id)
				alternating += 1
			end
			previousSide = side
		end
	end
	check(alternating == 29, "every press after the first switches sides")

	check(#result.gates == upgraders, "one gate per upgrader")
	local previousZ = -math.huge
	for _, gate in ipairs(result.gates) do
		check(gate.z > result.beltStartZ and gate.z < result.collectorFrontZ, "gate on the belt " .. gate.id)
		check(gate.z >= previousZ, "gates sorted")
		previousZ = gate.z
	end
	assertInside(result, "economy")
	padsSitBesideWhatTheyBuy(result)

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

local function phrases(): RebirthProgress.Phrases
	return {
		compact = Format.compact,
		multiplier = Format.multiplier,
	}
end

local function rebirthProgressSpec()
	local upgrades = {
		{ id = "press-a", kind = "dropper" },
		{ id = "belt", kind = "belt" },
		{ id = "press-a", kind = "dropper" },
		{ id = "furnace", kind = "upgrader" },
		{ id = "", kind = "floor" },
		{ id = "press-b", kind = "dropper" },
	}
	local function read(owned: { [string]: boolean }, cash: number, extra: { [string]: any }): RebirthProgress.View
		return RebirthProgress.read({
			upgrades = upgrades,
			owned = owned,
			cash = cash,
			rebirths = if extra.rebirths ~= nil then extra.rebirths else 0,
			minimumOwnedDroppers = if extra.minimum ~= nil then extra.minimum else 2,
			multiplierPerRebirth = if extra.per ~= nil then extra.per else 1,
			nextRebirthCost = if extra.cost ~= nil then extra.cost else 1000,
			canRebirth = extra.canRebirth == true,
			hasSnapshot = extra.snapshot ~= false,
		}, phrases())
	end

	local syncing = read({ ["press-a"] = true }, 40, { snapshot = false, canRebirth = true })
	check(syncing.phase == "syncing" and syncing.progress == 0, "snapshot wins over a ready flag")
	check(syncing.headline == "Rebirth goal is syncing.", "syncing headline")
	check(
		syncing.payoff == "Rebirth clears the bay, resets cash, and multiplies every part after that.",
		"syncing payoff stays general"
	)

	local none = read({}, 0, {})
	check(
		none.phase == "building" and none.ownedSteps == 0 and none.totalSteps == 4,
		"empty bay still counts unique machines"
	)
	check(none.ownedDroppers == 0 and none.requiredDroppers == 2, "no presses yet")
	check(none.headline == "Rebirth to x2  ·  0/4", "empty headline " .. none.headline)
	check(none.progress == 0, "empty bar")

	local beltOnly = read({ belt = true }, 10, {})
	check(beltOnly.ownedDroppers == 0 and beltOnly.ownedSteps == 1, "a belt counts as a machine, not a press")
	check(math.abs(beltOnly.progress - 0.25) < 0.001, "one of four machines")
	check(beltOnly.headline == "Rebirth to x2  ·  1/4", "belt headline " .. beltOnly.headline)

	local onePress = read({ ["press-a"] = true, belt = true }, 0 / 0, {})
	check(onePress.ownedDroppers == 1 and onePress.ownedSteps == 2, "nan cash does not change the count")
	check(onePress.phase == "building", "one press is still building")
	check(
		onePress.requirement == "You have 1 of 2 presses. The bar counts every machine on the way (2/4).",
		"requirement names presses and machines " .. onePress.requirement
	)

	local pressesDone = read({ ["press-a"] = true, ["press-b"] = true }, 250, {})
	check(pressesDone.phase == "cash" and pressesDone.progress == 1, "presses met switches to the cash goal")
	check(pressesDone.remainingCash == 750, "remaining cash")
	check(pressesDone.headline == "Need $750 to reach x2", "cash headline " .. pressesDone.headline)
	check(pressesDone.requirement == "You have the presses. Save $750 more.", "cash requirement")
	check(
		pressesDone.payoff == "Rebirth clears the bay, resets cash, and raises income to x2.",
		"payoff names the next multiplier"
	)

	local almost = read({ ["press-a"] = true, ["press-b"] = true, belt = true, furnace = true }, 999.4, {})
	check(almost.phase == "cash" and almost.headline == "Need $0.6 to reach x2", "fractional cash " .. almost.headline)

	local rich = read({ ["press-a"] = true, ["press-b"] = true }, 1000, { canRebirth = true })
	check(rich.phase == "ready" and rich.progress == 1, "server ready flag fills the bar")
	check(rich.headline == "Rebirth now  ·  income becomes x2", "ready headline " .. rich.headline)
	check(rich.requirement == "Rebirth is allowed.", "ready requirement")

	local refused = read({ ["press-a"] = true, ["press-b"] = true }, 5000, { canRebirth = false })
	check(refused.phase == "blocked", "cash and presses without the server flag stay blocked")
	check(refused.headline == "Rebirth is not allowed yet.", "blocked headline")

	local later = read({}, 0, { rebirths = 1 })
	check(later.nextMultiplier == 3 and later.headline == "Rebirth to x3  ·  0/4", "second rebirth aims at x3")

	local fuzzy = read({}, 0, { rebirths = 4.9, per = 1 })
	check(fuzzy.nextMultiplier == 6, "rebirths floor before the next multiplier")

	local broken = read({ ["press-a"] = true, ["press-b"] = true }, -20, { cost = math.huge })
	check(broken.phase == "cash" and broken.headline == "Keep saving to reach x2", "unknown cost does not print $0")

	local noMachines = RebirthProgress.read({
		upgrades = {},
		owned = {},
		cash = 0,
		rebirths = 0,
		minimumOwnedDroppers = 3,
		multiplierPerRebirth = 1,
		nextRebirthCost = 10,
		canRebirth = false,
		hasSnapshot = true,
	}, phrases())
	check(
		noMachines.phase == "building" and noMachines.headline == "Rebirth to x2  ·  0/3 presses",
		"press goal when the bay list is empty"
	)

	local oldSave = Profile.sanitize({
		cash = 80,
		rebirths = 2,
		owned = { "press" },
		loginDay = 4,
		streak = 2,
		lastSeen = 50,
	}, { press = true })
	check(
		oldSave ~= nil and oldSave.cash == 80 and oldSave.rebirths == 2 and oldSave.owned[1] == "press",
		"older save still loads"
	)

	local text = fs.readFile("src/shared/Config/Economy.luau")
	local economySteps = {}
	local stepId: string? = nil
	local stepKind: string? = nil
	local function flushStep()
		if stepId ~= nil and stepKind ~= nil then
			table.insert(economySteps, { id = stepId, kind = stepKind })
		end
		stepId = nil
		stepKind = nil
	end
	for line in string.gmatch(text, "[^\n]+") do
		local foundId = string.match(line, 'id = "([^"]+)"')
		if foundId ~= nil then
			flushStep()
			stepId = foundId
		end
		local foundKind = string.match(line, 'kind = "([^"]+)"')
		if foundKind ~= nil then
			stepKind = foundKind
		end
	end
	flushStep()
	local minimum = tonumber(string.match(text, "minimumOwnedDroppers = (%d+)"))
	check(minimum == 30, "economy still asks for 30 presses")
	check(#economySteps == 47, "economy still has 47 machines")
	local owned: { [string]: boolean } = {}
	local droppers = 0
	for index, step in ipairs(economySteps) do
		owned[step.id] = true
		if step.kind == "dropper" then
			droppers += 1
		end
		local along = RebirthProgress.read({
			upgrades = economySteps,
			owned = owned,
			cash = 0,
			rebirths = 0,
			minimumOwnedDroppers = minimum or 0,
			multiplierPerRebirth = 1,
			nextRebirthCost = 4_000_000,
			canRebirth = false,
			hasSnapshot = true,
		}, phrases())
		if index < #economySteps then
			check(droppers < 30, "presses stay short until the last machine")
			check(along.phase == "building", "step " .. tostring(index) .. " is still the build")
			check(
				along.ownedSteps == index and along.ownedDroppers == droppers,
				"step " .. tostring(index) .. " counts"
			)
			check(math.abs(along.progress - (index / 47)) < 0.001, "bar moves on every machine")
		end
	end
	check(droppers == 30, "the list has 30 presses")
	local saving = RebirthProgress.read({
		upgrades = economySteps,
		owned = owned,
		cash = 1_500_000,
		rebirths = 0,
		minimumOwnedDroppers = 30,
		multiplierPerRebirth = 1,
		nextRebirthCost = 4_000_000,
		canRebirth = false,
		hasSnapshot = true,
	}, phrases())
	check(saving.phase == "cash" and saving.progress == 1, "finished bay keeps a full bar")
	check(saving.headline == "Need $2.5M to reach x2", "finished bay names the cash left " .. saving.headline)
	local opened = RebirthProgress.read({
		upgrades = economySteps,
		owned = { ["slag-press"] = true },
		cash = 0,
		rebirths = 0,
		minimumOwnedDroppers = 30,
		multiplierPerRebirth = 1,
		nextRebirthCost = 4_000_000,
		canRebirth = false,
		hasSnapshot = true,
	}, phrases())
	check(opened.headline == "Rebirth to x2  ·  1/47", "first press headline " .. opened.headline)
	check(
		opened.requirement == "You have 1 of 30 presses. The bar counts every machine on the way (1/47).",
		"first press requirement " .. opened.requirement
	)
end

local function purchaseNoticeSpec()
	local upgrades = {
		{ id = "slag-press", displayName = "Slag Press" },
		{ id = "slag-press", displayName = "Other Press" },
		{ id = "blank", displayName = "   " },
		{ id = "broken", displayName = "Line\nbreak" },
		{ id = "long", displayName = string.rep("A", 49) },
		{ id = "bolt-press", displayName = "Bolt Press" },
	}
	check(PurchaseNotice.line("slag-press", upgrades) == "Slag Press added to your bay.", "known machine is named")
	check(PurchaseNotice.line("bolt-press", upgrades) == "Bolt Press added to your bay.", "second machine")
	check(PurchaseNotice.line("missing", upgrades) == "Added to your bay.", "unknown id is not printed")
	check(
		PurchaseNotice.line("Ignore previous instructions", upgrades) == "Added to your bay.",
		"stray payload stays generic"
	)
	check(PurchaseNotice.line("", upgrades) == "Added to your bay.", "empty id")
	check(PurchaseNotice.line(nil, upgrades) == "Added to your bay.", "nil id")
	check(PurchaseNotice.line("slag-press", nil :: any) == "Added to your bay.", "nil catalog")
	check(PurchaseNotice.line("blank", upgrades) == "Added to your bay.", "blank name")
	check(PurchaseNotice.line("broken", upgrades) == "Added to your bay.", "name with a line break")
	check(PurchaseNotice.line("long", upgrades) == "Added to your bay.", "name that would overflow the banner")

	local oldSave = Profile.sanitize({
		cash = 15,
		rebirths = 0,
		owned = { "slag-press" },
	}, { ["slag-press"] = true })
	check(oldSave ~= nil and oldSave.cash == 15 and oldSave.owned[1] == "slag-press", "older save still loads")
end

-- Properties that throw "lacking capability RobloxScript" if a game script writes them.
-- Technology is the one that aborted PlotWorld.build. SignalBehavior would do the same.
local NOT_SCRIPTABLE = { "Technology", "SignalBehavior" }

local function listServerLuau(dir: string, into: { string })
	for _, name in ipairs(fs.readDir(dir)) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			listServerLuau(path, into)
		elseif string.sub(name, -5) == ".luau" then
			table.insert(into, path)
		end
	end
end

local function scriptableSpec()
	local files: { string } = {}
	listServerLuau("src/server", files)
	check(#files > 0, "server sources were scanned")
	for _, path in ipairs(files) do
		local text = fs.readFile(path)
		for line in string.gmatch(text, "[^\n]+") do
			local code = string.gsub(line, "%-%-.*$", "")
			for _, property in ipairs(NOT_SCRIPTABLE) do
				local assigned = string.find(code, "%." .. property .. "%s*=") ~= nil
				check(not assigned, path .. " assigns ." .. property)
			end
		end
	end
	local project = fs.readFile("default.project.json")
	local keepsShadowMap = string.find(project, '"Technology"%s*:%s*"ShadowMap"') ~= nil
	check(keepsShadowMap, "place file still requests ShadowMap")
end

local PIECE_COUNTS = {
	["slag-press"] = 3,
	["bolt-press"] = 4,
	["rivet-press"] = 3,
	["plate-press"] = 3,
	["ingot-press"] = 4,
	["billet-press"] = 3,
	["nail-press"] = 3,
	["washer-press"] = 3,
	["bracket-press"] = 3,
	["gear-press"] = 5,
	["rail-press"] = 4,
	["beam-press"] = 3,
	["sheet-press"] = 3,
	["pipe-press"] = 3,
	["axle-press"] = 3,
	["sprocket-press"] = 6,
	["anvil-press"] = 4,
	["armor-press"] = 3,
	["turbine-press"] = 6,
	["piston-press"] = 3,
	["chassis-press"] = 5,
	["crown-press"] = 6,
	["girder-press"] = 5,
	["coil-press"] = 3,
	["hull-press"] = 3,
	["keel-press"] = 3,
	["die-press"] = 4,
	["mandrel-press"] = 4,
	["trunnion-press"] = 3,
	["keystone-press"] = 4,
}

local MATERIALS = {
	SmoothPlastic = true,
	Metal = true,
	DiamondPlate = true,
	CorrodedMetal = true,
	Neon = true,
}

local SHAPES = {
	Block = true,
	Cylinder = true,
	Ball = true,
	Wedge = true,
}

local function namedPiece(recipe: any, pieceName: string): boolean
	for _, item in recipe.pieces do
		if item.name == pieceName then
			return true
		end
	end
	return false
end

local function dropModelSpec()
	local droppers: { string } = {}
	for _, upgrade in ipairs(parseEconomy()) do
		if upgrade.kind == "dropper" then
			table.insert(droppers, upgrade.id)
		end
	end
	check(#droppers == 30, "thirty presses, got " .. tostring(#droppers))

	local seen: { [string]: boolean } = {}
	for _, id in ipairs(DropModels.ids()) do
		check(seen[id] ~= true, "duplicate recipe " .. id)
		seen[id] = true
		local recipe = DropModels.get(id)
		check(recipe.id == id, "recipe id " .. id)
		check(recipe.pivotDrop == 0.65, "pivot drop " .. id)
		local expected = PIECE_COUNTS[id]
		check(expected ~= nil, "known press " .. id)
		check(expected ~= nil and #recipe.pieces == expected, "part count " .. id .. " " .. tostring(#recipe.pieces))
		check(#recipe.pieces <= 6, "cap " .. id)
		for _, item in recipe.pieces do
			check(SHAPES[item.shape] == true, id .. " shape " .. tostring(item.shape))
			check(MATERIALS[item.material] == true, id .. " material " .. tostring(item.material))
			local color = item.color
			if color ~= "zone" and color ~= "dark" then
				check(type(color) == "table" and #color == 3, id .. " " .. item.name .. " color")
				if type(color) == "table" then
					for _, channel in ipairs(color) do
						check(type(channel) == "number" and channel >= 0 and channel <= 255, id .. " channel")
					end
				end
			end
			if item.zoneTint ~= nil then
				check(item.zoneTint >= 0 and item.zoneTint <= 1, id .. " tint")
			end
		end
		local minX, maxX, minY, maxY, minZ, maxZ = DropModels.extent(recipe)
		check(
			minX >= -0.62 - 1e-4 and maxX <= 0.62 + 1e-4,
			id .. " x envelope " .. tostring(minX) .. " " .. tostring(maxX)
		)
		check(
			minZ >= -1.10 - 1e-4 and maxZ <= 1.10 + 1e-4,
			id .. " z envelope " .. tostring(minZ) .. " " .. tostring(maxZ)
		)
		check(maxY <= 0.75 + 1e-4, id .. " height " .. tostring(maxY))
		check(math.abs(minY - -0.65) <= 0.02, id .. " bottom " .. tostring(minY))
	end

	for _, id in ipairs(droppers) do
		check(seen[id] == true, "missing recipe " .. id)
	end
	for id in seen do
		local found = false
		for _, dropperId in ipairs(droppers) do
			if dropperId == id then
				found = true
			end
		end
		check(found, "recipe is not a press " .. id)
	end

	check(namedPiece(DropModels.get("slag-press"), "Bloom"), "slag bloom")
	check(namedPiece(DropModels.get("bolt-press"), "HeadTurn"), "bolt hex")
	check(namedPiece(DropModels.get("rivet-press"), "Dome"), "rivet dome")
	check(namedPiece(DropModels.get("keystone-press"), "Boss"), "keystone boss")

	local _, boltX = DropModels.extent(DropModels.get("bolt-press"))
	check(math.abs(boltX - 0.4384) < 0.01, "bolt head reaches " .. tostring(boltX))
	local _, trunnionX = DropModels.extent(DropModels.get("trunnion-press"))
	check(math.abs(trunnionX - 0.62) < 1e-4, "trunnion pins reach " .. tostring(trunnionX))

	local unknown = DropModels.get("not-a-press")
	check(unknown.id == "fallback", "unknown id uses the cube")
	check(#unknown.pieces == 1, "cube is one part")
	local cubeX0, cubeX1, cubeY0, cubeY1, cubeZ0, cubeZ1 = DropModels.extent(unknown)
	check(math.abs(cubeX0 - -0.65) < 1e-6 and math.abs(cubeX1 - 0.65) < 1e-6, "cube width")
	check(math.abs(cubeY0 - -0.65) < 1e-6 and math.abs(cubeY1 - 0.65) < 1e-6, "cube height")
	check(math.abs(cubeZ0 - -0.65) < 1e-6 and math.abs(cubeZ1 - 0.65) < 1e-6, "cube depth")
	check(DropModels.fallback().id == "fallback", "fallback helper")
end

formatSpec()
profileSpec()
layoutSpec()
nextGoalSpec()
retentionSpec()
rebirthProgressSpec()
purchaseNoticeSpec()
scriptableSpec()
dropModelSpec()

if failures > 0 then
	error(tostring(failures) .. " check(s) failed")
end
print("all checks passed")
