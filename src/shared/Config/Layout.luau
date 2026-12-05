--!strict
-- Plot geometry in studs, relative to each plot's center on the floor.
-- +X is right of the belt, +Z is toward the collector, -Z is the entrance.
--
-- Droppers stand in two staggered columns on the left of the belt, upstream.
-- Each chute aims at the belt. Furnace arches are downstream of that bank, so a
-- part still passes every owned upgrader.
--
-- Buttons sit beside the thing they buy, on a side you can walk:
--   dropper    outer side of that press, with a lane between the columns
--   furnace    just off the left of its arch
--   belt       just off the right of the belt, at the bay that upgrade speeds up
--   floor      on the left path, at the front row of the wing it opens
--   collector  just off the left of the collector
-- The console or motor sits a step toward the collector from its button, so the
-- walk up to the pad stays open. Belt length can change without changing travel
-- time: authored belt speeds are scaled by beltLength / beltReferenceLength.

local Layout = {}

Layout.plotWidth = 148
Layout.plotGap = 96
-- The baseplate's top face is Y=0. The bay slab is one stud thick on that face.
Layout.baseplateTop = 0
Layout.baseplateThickness = 20
Layout.floorThickness = 1
Layout.floorTop = Layout.baseplateTop + Layout.floorThickness
Layout.claimLift = 0.08
Layout.spawnThickness = 0.6
Layout.approachLength = 28
Layout.padHeight = 0.7
Layout.padSize = 5.5
Layout.beltHalfWidth = 4.5
Layout.beltHeight = 1
Layout.beltX = 0
-- Authored speed 16 crosses this many studs in 8.5s, matching the old belt.
Layout.beltReferenceLength = 136

local ROW_PITCH = 9.5
local COLUMN_STAGGER = 4.75
local DROPPER_HALF = 1.65
local PAD_HALF = Layout.padSize / 2
local OWN_GAP = 1.2
local COLUMN_LANE = 4
local BESIDE = DROPPER_HALF + PAD_HALF + OWN_GAP
local NEAR_X = -(Layout.beltHalfWidth + 2.6)
local NEAR_PAD_X = NEAR_X - BESIDE
local FAR_X = NEAR_PAD_X - PAD_HALF - COLUMN_LANE - DROPPER_HALF
local FAR_PAD_X = FAR_X - BESIDE
local NEAR_LIP_Y = 4.8
local FAR_LIP_Y = 7.2
local MOUTH_RAISE = 1.7
local FURNACE_GAP = 10
local FURNACE_STEP = 16
local FRONT_CLAIM = 22
local FRONT_BELT = 36
local FRONT_FIRST_DROP = 52
local COLLECTOR_AFTER = 18
local LINE_PAD_X = 9.4
local STATION_SHIFT = 6.2
local COLLECTOR_BIN = 7.2
local TAIL = 26
local FLOOR_PAD_X = -45
local PAD_Y = Layout.floorTop + Layout.padHeight / 2
local WALK_X = 38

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
	floorCenterY: number,
	claimCenterY: number,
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

function Layout.floorCenterY(): number
	return Layout.baseplateTop + Layout.floorThickness / 2
end

function Layout.claimCenterY(): number
	return Layout.floorTop + Layout.claimLift + Layout.padHeight / 2
end

function Layout.baseplateCenterY(): number
	return Layout.baseplateTop - Layout.baseplateThickness / 2
end

function Layout.plotOrigins(plotCount: number, result: Result): { number }
	local count = math.max(1, plotCount)
	local stride = result.plotWidth + result.plotGap
	local total = stride * count - result.plotGap
	local first = -total / 2 + result.plotWidth / 2
	local origins: { number } = {}
	for index = 1, count do
		origins[index] = first + (index - 1) * stride
	end
	return origins
end

export type SpawnPoint = {
	x: number,
	y: number,
	z: number,
}

-- One stand on each bay's approach, sharing that bay's X so the claim pad is straight ahead.
function Layout.spawnPoints(plotCount: number, result: Result): { SpawnPoint }
	local front = -result.plotDepth / 2
	local z = front - Layout.approachLength / 2
	local y = Layout.floorTop + Layout.spawnThickness / 2
	local points: { SpawnPoint } = {}
	for _, originX in ipairs(Layout.plotOrigins(plotCount, result)) do
		table.insert(points, {
			x = originX,
			y = y,
			z = z,
		})
	end
	return points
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
	local lastDropperFromFront = FRONT_BELT
	if dropperCount > 0 then
		local rows = math.ceil(dropperCount / 2)
		lastDropperFromFront = FRONT_FIRST_DROP + (rows - 1) * ROW_PITCH + COLUMN_STAGGER
	end
	local furnaceStartFromFront = lastDropperFromFront + FURNACE_GAP
	local lastFurnaceFromFront = furnaceStartFromFront
	if upgraderCount > 0 then
		lastFurnaceFromFront = furnaceStartFromFront + (upgraderCount - 1) * FURNACE_STEP
	end
	local collectorCenterFromFront = lastFurnaceFromFront + COLLECTOR_AFTER
	local depth = collectorCenterFromFront + TAIL
	local front = -depth / 2
	local back = depth / 2
	local zFirst = front + FRONT_FIRST_DROP
	local beltStartZ = front + FRONT_BELT
	local furnaceStart = front + furnaceStartFromFront
	local collectorCenterZ = front + collectorCenterFromFront
	local collectorFrontZ = collectorCenterZ - 6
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

	-- Place the pad, then keep its machine a fixed step away if the pad has to shift.
	local function place(slot: Slot, padX: number, padZ: number, machineDX: number, machineDZ: number): number
		slot.padX = padX
		local placedZ = claimPad(padX, padZ)
		slot.padZ = placedZ
		slot.machineX = padX + machineDX
		slot.machineZ = placedZ + machineDZ
		table.insert(slots, slot)
		return placedZ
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
			local padX = if near then NEAR_PAD_X else FAR_PAD_X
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
				side = -1,
				machineX = machineX,
				machineY = machineY(item.kind),
				machineZ = z,
				padX = padX,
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
			local placedZ = place(slot, padX, z, machineX - padX, 0)
			slot.mouthZ = placedZ
			slot.lipZ = placedZ
			if firstDropper == nil then
				firstDropper = slot
			end
		end
	end

	local collector: Item? = nil
	local featureItems: { Item } = {}
	for _, item in ipairs(items) do
		if item.kind == "dropper" then
			continue
		end
		if item.kind == "collector" and collector == nil then
			collector = item
			continue
		end
		table.insert(featureItems, item)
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
	for _, item in ipairs(items) do
		if item.kind == "upgrader" then
			furnaceZ[item.id] = furnaceStart + furnaceIndex * FURNACE_STEP
			furnaceIndex += 1
		end
	end

	local function edgeFor(zoneIndex: number): number
		local span = dropperSpanByZone[zoneIndex]
		if span ~= nil then
			return span.min
		end
		return centerFor(zoneIndex)
	end

	local gates: { Gate } = {}
	for _, item in ipairs(featureItems) do
		local padX = LINE_PAD_X
		local padZ = centerFor(item.zone)
		local machineDX = 0
		local machineDZ = STATION_SHIFT
		if item.kind == "upgrader" then
			padX = -LINE_PAD_X
			local downstream = furnaceZ[item.id]
			if downstream ~= nil then
				padZ = downstream
			end
		elseif item.kind == "floor" then
			padX = FLOOR_PAD_X
			padZ = edgeFor(item.zone)
			machineDX = STATION_SHIFT
			machineDZ = 0
		elseif item.kind == "belt" then
			padX = LINE_PAD_X
			padZ = centerFor(item.zone)
		end
		local slot: Slot = {
			id = item.id,
			kind = item.kind,
			zone = item.zone,
			side = if padX < 0 then -1 else 1,
			machineX = padX + machineDX,
			machineY = machineY(item.kind),
			machineZ = padZ + machineDZ,
			padX = padX,
			padY = PAD_Y,
			padZ = padZ,
			lane = 0,
			gateZ = if item.kind == "upgrader" then padZ else nil,
			multiplier = if item.kind == "upgrader" then item.multiplier else nil,
		}
		local placedZ = place(slot, padX, padZ, machineDX, machineDZ)
		if item.kind == "upgrader" then
			slot.gateZ = placedZ
			table.insert(gates, {
				id = item.id,
				z = placedZ,
				multiplier = item.multiplier,
			})
		end
	end

	if collector ~= nil then
		local slot: Slot = {
			id = collector.id,
			kind = collector.kind,
			zone = collector.zone,
			side = -1,
			machineX = -LINE_PAD_X,
			machineY = machineY(collector.kind),
			machineZ = collectorCenterZ + COLLECTOR_BIN,
			padX = -LINE_PAD_X,
			padY = PAD_Y,
			padZ = collectorCenterZ,
			lane = 0,
			gateZ = nil,
			multiplier = nil,
		}
		place(slot, -LINE_PAD_X, collectorCenterZ, 0, COLLECTOR_BIN)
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
		floorCenterY = Layout.floorCenterY(),
		claimCenterY = Layout.claimCenterY(),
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
