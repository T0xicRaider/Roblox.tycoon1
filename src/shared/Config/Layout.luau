--!strict
-- Plot geometry in studs, relative to each plot's center on the floor.
-- +X is right of the belt, +Z is toward the collector, -Z is the entrance.
--
-- Droppers stand in two staggered columns on the pad side (-X) of the belt,
-- upstream. Each chute aims at the belt. Furnace arches are downstream of that
-- bank, so a part still passes every owned upgrader.
--
--   0      belt
--   7.1    near dropper column
--   13.6   far dropper column
--   17–24  dropper buttons, then the walkway at 38
--   48/58  button and console for a furnace, belt, or floor
--   74     wall
--
-- Buttons sit on the walkway side of the machine they buy. Belt length can change
-- without changing travel time: authored belt speeds are scaled by
-- beltLength / beltReferenceLength.

local Layout = {}

Layout.plotWidth = 148
Layout.plotGap = 96
Layout.floorTop = 1
Layout.padHeight = 0.7
Layout.padSize = 5.5
Layout.beltHalfWidth = 4.5
Layout.beltHeight = 1
Layout.beltX = 0
-- Authored speed 16 crosses this many studs in 8.5s, matching the old belt.
Layout.beltReferenceLength = 136

local ROW_PITCH = 7
local COLUMN_STAGGER = ROW_PITCH * 0.5
local COLUMN_GAP = 6.5
local PAD_OUTSET = 10
local PAD_SIDE = -1
local NEAR_X = PAD_SIDE * (Layout.beltHalfWidth + 2.6)
local FAR_X = NEAR_X + PAD_SIDE * COLUMN_GAP
local NEAR_LIP_Y = 4.8
local FAR_LIP_Y = 7.2
local MOUTH_RAISE = 1.7
local FURNACE_GAP = 6
local FRONT_CLAIM = 22
local FRONT_BELT = 36
local FRONT_FIRST_DROP = 52
local BACK_MARGIN = 28
local FEATURE_SPREAD = 9
local PAD_Y = Layout.floorTop + Layout.padHeight / 2
local WALK_X = 38
local FEATURE_X = 58
local FEATURE_PAD_X = 48
local COLLECTOR_MACHINE_X = 18
local COLLECTOR_PAD_X = 30

export type Slot = {
	id: string,
	kind: string,
	zone: number,
	side: number,
	machineX: number,
	machineY: number,
	machineZ: number,
	padX: number,
	padY: number,
	padZ: number,
	lane: number,
	gateZ: number?,
	multiplier: number?,
	mouthX: number?,
	mouthY: number?,
	mouthZ: number?,
	lipX: number?,
	lipY: number?,
	lipZ: number?,
}

export type Gate = {
	id: string,
	z: number,
	multiplier: number,
}

export type Zone = {
	index: number,
	z0: number,
	z1: number,
}

export type GuidePoint = {
	x: number,
	z: number,
}

export type Result = {
	plotWidth: number,
	plotDepth: number,
	plotGap: number,
	floorTop: number,
	padHeight: number,
	padSize: number,
	beltHalfWidth: number,
	beltHeight: number,
	beltX: number,
	beltReferenceLength: number,
	beltStartZ: number,
	collectorFrontZ: number,
	collectorCenterZ: number,
	beltLength: number,
	claimX: number,
	claimZ: number,
	claimSizeX: number,
	claimSizeZ: number,
	arrivalX: number,
	arrivalZ: number,
	lookX: number,
	lookZ: number,
	slots: { Slot },
	zones: { Zone },
	gates: { Gate },
	guide: { GuidePoint },
}

local function machineY(kind: string): number
	if kind == "dropper" then
		return Layout.floorTop + 1.1
	elseif kind == "upgrader" then
		return Layout.floorTop + 1.4
	elseif kind == "belt" then
		return Layout.floorTop + 1.2
	elseif kind == "floor" then
		return Layout.floorTop + 3.2
	elseif kind == "collector" then
		return Layout.floorTop + 1.6
	end
	return Layout.floorTop
end

local function sideFor(kind: string): number
	-- Furnace consoles on the left, belt and floor consoles on the right.
	if kind == "belt" or kind == "floor" then
		return 1
	end
	return -1
end

function Layout.baseplateSize(plotCount: number, result: Result): number
	local count = math.max(1, plotCount)
	local spanX = count * result.plotWidth + math.max(0, count - 1) * result.plotGap + 360
	local spanZ = result.plotDepth + 480
	return math.max(2000, spanX, spanZ)
end

function Layout.compute(upgrades: { any }): Result
	type Item = {
		id: string,
		kind: string,
		multiplier: number,
		zone: number,
	}

	local items: { Item } = {}
	local seen: { [string]: boolean } = {}
	local zone = 0
	local any = false
	for _, upgrade in ipairs(upgrades) do
		local id = upgrade.id
		local kind = upgrade.kind
		if typeof(id) == "string" and id ~= "" and typeof(kind) == "string" and seen[id] ~= true then
			seen[id] = true
			if kind == "floor" and any then
				zone += 1
			end
			any = true
			local multiplier = 1
			local rawMultiplier = upgrade.valueMultiplier
			if
				typeof(rawMultiplier) == "number"
				and rawMultiplier == rawMultiplier
				and rawMultiplier > 0
				and rawMultiplier < math.huge
			then
				multiplier = rawMultiplier
			end
			table.insert(items, {
				id = id,
				kind = kind,
				multiplier = multiplier,
				zone = zone,
			})
		end
	end

	local dropperCount = 0
	local upgraderCount = 0
	for _, item in ipairs(items) do
		if item.kind == "dropper" then
			dropperCount += 1
		elseif item.kind == "upgrader" then
			upgraderCount += 1
		end
	end
	local rows = if dropperCount > 0 then math.ceil(dropperCount / 2) else 1
	local bank = (rows - 1) * ROW_PITCH
	if dropperCount > 0 then
		bank += COLUMN_STAGGER
	end
	local furnaceSpan = if upgraderCount > 1 then (upgraderCount - 1) * FEATURE_SPREAD else 0
	local furnaceRun = math.max(18, furnaceSpan)
	local depth = FRONT_FIRST_DROP + bank + FURNACE_GAP + furnaceRun + 14 + BACK_MARGIN
	local front = -depth / 2
	local back = depth / 2
	local zFirst = front + FRONT_FIRST_DROP
	local beltStartZ = front + FRONT_BELT
	local lastDropperZ = if dropperCount > 0
		then zFirst + (math.ceil(dropperCount / 2) - 1) * ROW_PITCH + COLUMN_STAGGER
		else beltStartZ
	local furnaceStart = lastDropperZ + FURNACE_GAP
	local collectorFrontZ = furnaceStart + furnaceRun + 8
	local collectorCenterZ = collectorFrontZ + 6
	local claimZ = front + FRONT_CLAIM
	local beltLength = math.max(4, collectorFrontZ - beltStartZ)
	local padLimit = depth / 2 - Layout.padSize

	type Span = { min: number, max: number }
	local dropperSpanByZone: { [number]: Span } = {}
	local slots: { Slot } = {}
	local reserved: { { x: number, z: number } } = {}

	local function collides(x: number, z: number): boolean
		local gap = Layout.padSize + 0.75
		for _, pad in ipairs(reserved) do
			if math.abs(pad.x - x) < gap and math.abs(pad.z - z) < gap then
				return true
			end
		end
		return false
	end

	local function claimPad(x: number, z: number): number
		local step = Layout.padSize + 1.25
		for attempt = 0, 18 do
			local sign = if attempt % 2 == 0 then 1 else -1
			local shift = sign * math.ceil(attempt / 2) * step
			local tryZ = math.clamp(z + shift, -padLimit, padLimit)
			if not collides(x, tryZ) then
				table.insert(reserved, { x = x, z = tryZ })
				return tryZ
			end
		end
		local fallback = math.clamp(z, -padLimit, padLimit)
		table.insert(reserved, { x = x, z = fallback })
		return fallback
	end

	local function addSlot(slot: Slot)
		slot.padZ = claimPad(slot.padX, slot.padZ)
		table.insert(slots, slot)
	end

	local dropperIndex = 0
	local firstDropper: Slot? = nil
	for _, item in ipairs(items) do
		if item.kind == "dropper" then
			dropperIndex += 1
			local row = math.floor((dropperIndex - 1) / 2)
			local near = dropperIndex % 2 == 1
			local z = zFirst + row * ROW_PITCH + (if near then 0 else COLUMN_STAGGER)
			local machineX = if near then NEAR_X else FAR_X
			local lipY = if near then NEAR_LIP_Y else FAR_LIP_Y
			local span = dropperSpanByZone[item.zone]
			if span == nil then
				dropperSpanByZone[item.zone] = { min = z, max = z }
			else
				span.min = math.min(span.min, z)
				span.max = math.max(span.max, z)
			end
			local slot: Slot = {
				id = item.id,
				kind = item.kind,
				zone = item.zone,
				side = PAD_SIDE,
				machineX = machineX,
				machineY = machineY(item.kind),
				machineZ = z,
				padX = machineX + PAD_SIDE * PAD_OUTSET,
				padY = PAD_Y,
				padZ = z,
				lane = if near then -0.7 else 0.7,
				gateZ = nil,
				multiplier = nil,
				mouthX = machineX + 1.15,
				mouthY = lipY + MOUTH_RAISE,
				mouthZ = z,
				lipX = if near then Layout.beltX - 1.05 else Layout.beltX + 0.15,
				lipY = lipY,
				lipZ = z,
			}
			addSlot(slot)
			if firstDropper == nil then
				firstDropper = slot
			end
		end
	end

	local featuresByZone: { [number]: { Item } } = {}
	local collector: Item? = nil
	for _, item in ipairs(items) do
		if item.kind == "dropper" then
			continue
		end
		if item.kind == "collector" and collector == nil then
			collector = item
			continue
		end
		local group = featuresByZone[item.zone]
		if group == nil then
			group = {}
			featuresByZone[item.zone] = group
		end
		table.insert(group, item)
	end

	local centers: { [number]: number } = {}
	do
		local seenZone: { [number]: boolean } = {}
		local ordered: { number } = {}
		for _, item in ipairs(items) do
			if seenZone[item.zone] ~= true then
				seenZone[item.zone] = true
				table.insert(ordered, item.zone)
			end
		end
		local empty: { number } = {}
		for _, index in ipairs(ordered) do
			local span = dropperSpanByZone[index]
			if span ~= nil then
				centers[index] = (span.min + span.max) / 2
			else
				table.insert(empty, index)
			end
		end
		for position, index in ipairs(empty) do
			local alpha = position / (#empty + 1)
			centers[index] = beltStartZ + (collectorFrontZ - beltStartZ) * alpha
		end
	end

	local function centerFor(zoneIndex: number): number
		local center = centers[zoneIndex]
		if center ~= nil then
			return center
		end
		return (beltStartZ + collectorFrontZ) / 2
	end

	local furnaceZ: { [string]: number } = {}
	local furnaceIndex = 0
	local furnaceEnd = math.max(furnaceStart, collectorFrontZ - 5)
	for _, item in ipairs(items) do
		if item.kind == "upgrader" then
			furnaceIndex += 1
			local z = (furnaceStart + furnaceEnd) / 2
			if upgraderCount > 1 then
				local alpha = (furnaceIndex - 1) / (upgraderCount - 1)
				z = furnaceStart + (furnaceEnd - furnaceStart) * alpha
			end
			furnaceZ[item.id] = z
		end
	end

	local gates: { Gate } = {}
	for zoneIndex, group in featuresByZone do
		local left: { Item } = {}
		local right: { Item } = {}
		for _, item in ipairs(group) do
			if sideFor(item.kind) < 0 then
				table.insert(left, item)
			else
				table.insert(right, item)
			end
		end
		local function placeSide(sideItems: { Item }, side: number)
			local span = (#sideItems - 1) * FEATURE_SPREAD
			local z0 = centerFor(zoneIndex) - span / 2
			for index, item in ipairs(sideItems) do
				local z = z0 + (index - 1) * FEATURE_SPREAD
				if item.kind == "upgrader" then
					local downstream = furnaceZ[item.id]
					if downstream ~= nil then
						z = downstream
					end
				end
				local slot: Slot = {
					id = item.id,
					kind = item.kind,
					zone = item.zone,
					side = side,
					machineX = side * FEATURE_X,
					machineY = machineY(item.kind),
					machineZ = z,
					padX = side * FEATURE_PAD_X,
					padY = PAD_Y,
					padZ = z,
					lane = 0,
					gateZ = if item.kind == "upgrader" then z else nil,
					multiplier = if item.kind == "upgrader" then item.multiplier else nil,
				}
				addSlot(slot)
				if item.kind == "upgrader" then
					table.insert(gates, {
						id = item.id,
						z = z,
						multiplier = item.multiplier,
					})
				end
			end
		end
		placeSide(left, -1)
		placeSide(right, 1)
	end

	if collector ~= nil then
		local slot: Slot = {
			id = collector.id,
			kind = collector.kind,
			zone = collector.zone,
			side = 1,
			machineX = COLLECTOR_MACHINE_X,
			machineY = machineY(collector.kind),
			machineZ = collectorCenterZ,
			padX = COLLECTOR_PAD_X,
			padY = PAD_Y,
			padZ = collectorCenterZ,
			lane = 0,
			gateZ = nil,
			multiplier = nil,
		}
		addSlot(slot)
	end

	table.sort(gates, function(a: Gate, b: Gate): boolean
		if a.z == b.z then
			return a.id < b.id
		end
		return a.z < b.z
	end)

	local zoneIndexes: { number } = {}
	for index in dropperSpanByZone do
		table.insert(zoneIndexes, index)
	end
	table.sort(zoneIndexes)
	local zones: { Zone } = {}
	for position, index in ipairs(zoneIndexes) do
		local span = dropperSpanByZone[index]
		zones[position] = {
			index = index,
			z0 = span.min,
			z1 = span.max,
		}
	end
	if #zones == 0 then
		table.insert(zones, { index = 0, z0 = front + 4, z1 = back - 4 })
	else
		for position = 1, #zones - 1 do
			local mid = (zones[position].z1 + zones[position + 1].z0) / 2
			zones[position].z1 = mid
			zones[position + 1].z0 = mid
		end
		zones[1].z0 = front + 4
		zones[#zones].z1 = back - 4
	end

	local arrivalX = -WALK_X
	local arrivalZ = claimZ + 16
	local lookX = 0
	local lookZ = beltStartZ
	local opener = firstDropper
	if opener ~= nil then
		arrivalX = opener.side * WALK_X
		arrivalZ = opener.padZ - 14
		lookX = opener.machineX
		lookZ = opener.machineZ
	end

	local guide: { GuidePoint } = {}
	for step = 1, 4 do
		local alpha = step / 4
		table.insert(guide, {
			x = (arrivalX - 0) * alpha,
			z = claimZ + (arrivalZ - claimZ) * alpha,
		})
	end

	return {
		plotWidth = Layout.plotWidth,
		plotDepth = depth,
		plotGap = Layout.plotGap,
		floorTop = Layout.floorTop,
		padHeight = Layout.padHeight,
		padSize = Layout.padSize,
		beltHalfWidth = Layout.beltHalfWidth,
		beltHeight = Layout.beltHeight,
		beltX = Layout.beltX,
		beltReferenceLength = Layout.beltReferenceLength,
		beltStartZ = beltStartZ,
		collectorFrontZ = collectorFrontZ,
		collectorCenterZ = collectorCenterZ,
		beltLength = beltLength,
		claimX = 0,
		claimZ = claimZ,
		claimSizeX = 10,
		claimSizeZ = 8,
		arrivalX = arrivalX,
		arrivalZ = arrivalZ,
		lookX = lookX,
		lookZ = lookZ,
		slots = slots,
		zones = zones,
		gates = gates,
		guide = guide,
	}
end

return Layout
