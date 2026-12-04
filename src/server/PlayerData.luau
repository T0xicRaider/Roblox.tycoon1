--!strict

local Contract = require(game:GetService("ReplicatedStorage").Shared.Contract)

local Catalog = require(script.Parent:WaitForChild("Catalog"))

export type PlayerState = {
	cash: number,
	rebirths: number,
	owned: { [string]: boolean },
	plotIndex: number?,
	cashValue: NumberValue,
	rebirthsValue: NumberValue,
	lastSnapshotAt: number,
	snapshotVersion: number,
	snapshotQueued: boolean,
}

local SNAPSHOT_INTERVAL = 0.25
local DEFAULT_BELT_SPEED = 16

local states: { [Player]: PlayerState } = {}
local snapshotEvent: RemoteEvent? = nil

local PlayerData = {}

local function finite(value: number): boolean
	return value == value and value > -math.huge and value < math.huge
end

local function multiplierOf(state: PlayerState): number
	local value = 1 + state.rebirths * Catalog.rebirth().multiplierPerRebirth
	if not finite(value) then
		return 1
	end
	return value
end

local function upgraderProduct(state: PlayerState): number
	local product = 1
	for _, upgrade in ipairs(Catalog.list()) do
		if state.owned[upgrade.id] == true and upgrade.kind == "upgrader" then
			local multiplier = upgrade.valueMultiplier
			if multiplier ~= nil and finite(multiplier) then
				product *= multiplier
			end
		end
	end
	if not finite(product) then
		return 0
	end
	return product
end

local function incomePerSecondOf(state: PlayerState): number
	local rate = 0
	for _, upgrade in ipairs(Catalog.list()) do
		if state.owned[upgrade.id] == true and upgrade.kind == "dropper" then
			local perDrop = upgrade.cashPerDrop
			local interval = upgrade.dropInterval
			if perDrop ~= nil and interval ~= nil and finite(perDrop) and finite(interval) and interval > 0 then
				rate += perDrop / interval
			end
		end
	end
	local value = rate * multiplierOf(state) * upgraderProduct(state)
	if not finite(value) then
		return 0
	end
	return value
end

local function nextRebirthCostOf(state: PlayerState): number
	local rebirth = Catalog.rebirth()
	local value = rebirth.baseCost * (rebirth.costGrowth ^ state.rebirths)
	if not finite(value) then
		return math.huge
	end
	return value
end

local function ownedDropperCount(state: PlayerState): number
	local count = 0
	for _, upgrade in ipairs(Catalog.list()) do
		if upgrade.kind == "dropper" and state.owned[upgrade.id] == true then
			count += 1
		end
	end
	return count
end

local function canRebirth(state: PlayerState): boolean
	if ownedDropperCount(state) < Catalog.rebirth().minimumOwnedDroppers then
		return false
	end
	if state.cash < nextRebirthCostOf(state) then
		return false
	end
	return true
end

local function capture(state: PlayerState): Contract.TycoonSnapshot
	local owned: { [string]: boolean } = {}
	for id, isOwned in state.owned do
		if isOwned then
			owned[id] = true
		end
	end
	return {
		cash = state.cash,
		rebirths = state.rebirths,
		multiplier = multiplierOf(state),
		incomePerSecond = incomePerSecondOf(state),
		owned = owned,
		nextRebirthCost = nextRebirthCostOf(state),
		canRebirth = canRebirth(state),
	}
end

local function mirror(player: Player, state: PlayerState)
	local attributes = Contract.Attributes
	player:SetAttribute(attributes.Cash, state.cash)
	player:SetAttribute(attributes.Rebirths, state.rebirths)
	player:SetAttribute(attributes.Multiplier, multiplierOf(state))
	player:SetAttribute(attributes.IncomePerSecond, incomePerSecondOf(state))
	state.cashValue.Value = state.cash
	state.rebirthsValue.Value = state.rebirths
end

local function emit(player: Player, state: PlayerState)
	local event = snapshotEvent
	if event == nil or player.Parent == nil then
		return
	end
	event:FireClient(player, capture(state))
end

function PlayerData.init(snapshot: RemoteEvent)
	snapshotEvent = snapshot
end

function PlayerData.add(player: Player)
	if states[player] ~= nil then
		return
	end
	local cash = Catalog.startingCash()
	if not finite(cash) then
		cash = 0
	end

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local cashValue = Instance.new("NumberValue")
	cashValue.Name = "Cash"
	cashValue.Value = cash
	cashValue.Parent = leaderstats
	local rebirthsValue = Instance.new("NumberValue")
	rebirthsValue.Name = "Rebirths"
	rebirthsValue.Value = 0
	rebirthsValue.Parent = leaderstats
	leaderstats.Parent = player

	local state: PlayerState = {
		cash = cash,
		rebirths = 0,
		owned = {},
		plotIndex = nil,
		cashValue = cashValue,
		rebirthsValue = rebirthsValue,
		lastSnapshotAt = 0,
		snapshotVersion = 0,
		snapshotQueued = false,
	}
	states[player] = state
	mirror(player, state)
end

function PlayerData.remove(player: Player)
	local state = states[player]
	if state ~= nil then
		state.snapshotVersion += 1
		state.snapshotQueued = false
	end
	states[player] = nil
end

function PlayerData.get(player: Player): PlayerState?
	return states[player]
end

function PlayerData.mirror(player: Player)
	local state = states[player]
	if state == nil then
		return
	end
	mirror(player, state)
end

function PlayerData.pushSnapshot(player: Player, immediate: boolean)
	local state = states[player]
	if state == nil then
		return
	end
	local now = os.clock()
	local elapsed = now - state.lastSnapshotAt
	if immediate or elapsed >= SNAPSHOT_INTERVAL then
		state.snapshotVersion += 1
		state.snapshotQueued = false
		state.lastSnapshotAt = now
		emit(player, state)
		return
	end
	if state.snapshotQueued then
		return
	end
	state.snapshotQueued = true
	local version = state.snapshotVersion
	task.delay(SNAPSHOT_INTERVAL - elapsed, function()
		if states[player] ~= state or state.snapshotVersion ~= version then
			state.snapshotQueued = false
			return
		end
		state.snapshotQueued = false
		state.lastSnapshotAt = os.clock()
		emit(player, state)
	end)
end

function PlayerData.addPartValue(player: Player, cashValue: number)
	if not finite(cashValue) or cashValue == 0 then
		return
	end
	local state = states[player]
	if state == nil then
		return
	end
	local payout = cashValue * multiplierOf(state)
	if not finite(payout) or payout == 0 then
		return
	end
	state.cash += payout
	mirror(player, state)
	PlayerData.pushSnapshot(player, false)
end

function PlayerData.canRebirth(state: PlayerState): boolean
	return canRebirth(state)
end

function PlayerData.beltSpeed(state: PlayerState): number
	local best: number? = nil
	for _, upgrade in ipairs(Catalog.list()) do
		if state.owned[upgrade.id] == true and upgrade.kind == "belt" then
			local speed = upgrade.beltSpeed
			if speed ~= nil and finite(speed) and speed > 0 and (best == nil or speed > best) then
				best = speed
			end
		end
	end
	if best == nil then
		return DEFAULT_BELT_SPEED
	end
	return best
end

function PlayerData.defaultBeltSpeed(): number
	return DEFAULT_BELT_SPEED
end

return PlayerData
