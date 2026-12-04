--!strict

local Players = game:GetService("Players")

local Contract = require(game:GetService("ReplicatedStorage").Shared.Contract)
local Profile = require(game:GetService("ReplicatedStorage").Shared.Profile)
local Retention = require(game:GetService("ReplicatedStorage").Shared.Retention)

local Catalog = require(script.Parent:WaitForChild("Catalog"))
local Persistence = require(script.Parent:WaitForChild("Persistence"))

export type PlayerState = {
	cash: number,
	rebirths: number,
	owned: { [string]: boolean },
	plotIndex: number?,
	pendingPlot: number?,
	cashValue: NumberValue?,
	rebirthsValue: NumberValue?,
	lastSnapshotAt: number,
	snapshotVersion: number,
	snapshotQueued: boolean,
	ready: boolean,
	saveEnabled: boolean,
	dirty: boolean,
	revision: number,
	saveInFlight: boolean,
	loginDay: number,
	streak: number,
	lastSeen: number,
	announceLogin: number,
	announceOffline: number,
}

local SNAPSHOT_INTERVAL = 0.25
-- Floor so a slower belt upgrade cannot reduce the speed the line already had.
local BASE_BELT_SPEED = 16
local AUTOSAVE_INTERVAL = 60

local states: { [Player]: PlayerState } = {}
local snapshotEvent: RemoteEvent? = nil
local onReady: ((player: Player) -> ())? = nil
local inited = false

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

local function ownedList(state: PlayerState): { string }
	local list: { string } = {}
	for id, isOwned in state.owned do
		if isOwned then
			table.insert(list, id)
		end
	end
	table.sort(list)
	return list
end

local function clampCash(value: number): number
	if not finite(value) or value < 0 then
		return 0
	end
	if value > Profile.MaxCash then
		return Profile.MaxCash
	end
	return value
end

local function mirror(player: Player, state: PlayerState)
	local attributes = Contract.Attributes
	player:SetAttribute(attributes.Cash, state.cash)
	player:SetAttribute(attributes.Rebirths, state.rebirths)
	player:SetAttribute(attributes.Multiplier, multiplierOf(state))
	player:SetAttribute(attributes.IncomePerSecond, incomePerSecondOf(state))
	local cashValue = state.cashValue
	local rebirthsValue = state.rebirthsValue
	if cashValue ~= nil then
		cashValue.Value = state.cash
	end
	if rebirthsValue ~= nil then
		rebirthsValue.Value = state.rebirths
	end
end

local function emit(player: Player, state: PlayerState)
	local event = snapshotEvent
	if event == nil or player.Parent == nil then
		return
	end
	local payload: { [string]: any } = capture(state) :: any
	if state.announceLogin > 0 then
		payload.loginReward = state.announceLogin
		payload.loginStreak = state.streak
	end
	if state.announceOffline > 0 then
		payload.offlineCash = state.announceOffline
	end
	state.announceLogin = 0
	state.announceOffline = 0
	event:FireClient(player, payload)
end

local function applyReturn(state: PlayerState, result: Persistence.LoadResult)
	local visit = Retention.visit(os.time(), {
		lastSeen = result.lastSeen,
		loginDay = result.loginDay,
		streak = result.streak,
	}, incomePerSecondOf(state), state.rebirths)
	local bonus = visit.loginReward + visit.offlineCash
	if bonus > 0 then
		state.cash = clampCash(state.cash + bonus)
	end
	state.loginDay = visit.loginDay
	state.streak = visit.streak
	state.lastSeen = os.time()
	state.announceLogin = visit.loginReward
	state.announceOffline = visit.offlineCash
	state.dirty = true
	state.revision += 1
end

local function attachLeaderstats(player: Player, state: PlayerState)
	local existing = player:FindFirstChild("leaderstats")
	if existing ~= nil then
		existing:Destroy()
	end
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local cashValue = Instance.new("NumberValue")
	cashValue.Name = "Cash"
	cashValue.Value = state.cash
	cashValue.Parent = leaderstats
	local rebirthsValue = Instance.new("NumberValue")
	rebirthsValue.Name = "Rebirths"
	rebirthsValue.Value = state.rebirths
	rebirthsValue.Parent = leaderstats
	leaderstats.Parent = player
	state.cashValue = cashValue
	state.rebirthsValue = rebirthsValue
end

local function applyLoaded(state: PlayerState, cash: number, rebirths: number, ownedIds: { string })
	state.cash = clampCash(cash)
	state.rebirths = math.clamp(math.floor(rebirths), 0, Profile.MaxRebirths)
	table.clear(state.owned)
	for _, id in ownedIds do
		state.owned[id] = true
	end
end

local function knownIds(): { [string]: boolean }
	local known: { [string]: boolean } = {}
	for _, upgrade in ipairs(Catalog.list()) do
		known[upgrade.id] = true
	end
	return known
end

local function saveAll(clearLock: boolean)
	local pending = 0
	for _, player in Players:GetPlayers() do
		pending += 1
		task.spawn(function()
			PlayerData.save(player, clearLock)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 25
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end

function PlayerData.init(snapshot: RemoteEvent)
	if inited then
		return
	end
	inited = true
	snapshotEvent = snapshot
	Persistence.start(knownIds())
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for _, player in Players:GetPlayers() do
				local state = states[player]
				if state == nil or not state.ready or not state.saveEnabled then
					continue
				end
				if state.dirty then
					PlayerData.save(player, false)
				elseif not Persistence.touch(player.UserId) and states[player] == state then
					state.saveEnabled = false
					warn(
						string.format(
							"[Foundry] Lost the save lock for %d. This session will not be saved.",
							player.UserId
						)
					)
				end
			end
		end
	end)
	game:BindToClose(function()
		saveAll(true)
	end)
end

function PlayerData.setOnReady(callback: (player: Player) -> ())
	onReady = callback
end

function PlayerData.add(player: Player)
	if states[player] ~= nil then
		return
	end
	local state: PlayerState = {
		cash = 0,
		rebirths = 0,
		owned = {},
		plotIndex = nil,
		pendingPlot = nil,
		cashValue = nil,
		rebirthsValue = nil,
		lastSnapshotAt = 0,
		snapshotVersion = 0,
		snapshotQueued = false,
		ready = false,
		saveEnabled = false,
		dirty = false,
		revision = 0,
		saveInFlight = false,
		loginDay = 0,
		streak = 0,
		lastSeen = 0,
		announceLogin = 0,
		announceOffline = 0,
	}
	states[player] = state

	task.spawn(function()
		local result = Persistence.load(player.UserId)
		if states[player] ~= state then
			if result.locked then
				Persistence.release(player.UserId)
			end
			return
		end

		local starting = Catalog.startingCash()
		if not finite(starting) then
			starting = 0
		end
		if result.status == "loaded" and result.cash ~= nil and result.rebirths ~= nil and result.owned ~= nil then
			applyLoaded(state, result.cash, result.rebirths, result.owned)
			state.saveEnabled = true
		elseif result.status == "new" then
			state.cash = clampCash(starting)
			state.rebirths = 0
			state.saveEnabled = true
		else
			state.cash = clampCash(starting)
			state.rebirths = 0
			state.saveEnabled = false
			local reason = if result.reason ~= nil then result.reason else result.status
			warn(
				string.format(
					"[Foundry] Not saving %d (%s). Enable Studio API access if this is a local test.",
					player.UserId,
					reason
				)
			)
		end
		if state.saveEnabled then
			applyReturn(state, result)
		end

		state.ready = true
		attachLeaderstats(player, state)
		mirror(player, state)
		PlayerData.pushSnapshot(player, true)
		if state.dirty then
			task.spawn(function()
				PlayerData.save(player, false)
			end)
		end
		local callback = onReady
		if callback ~= nil and states[player] == state then
			callback(player)
		end
	end)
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

local function bump(state: PlayerState)
	state.dirty = true
	state.revision += 1
end

function PlayerData.mark(player: Player)
	local state = states[player]
	if state ~= nil then
		bump(state)
	end
end

function PlayerData.save(player: Player, clearLock: boolean): boolean
	local state = states[player]
	if state == nil or not state.ready or not state.saveEnabled then
		return false
	end
	local userId = player.UserId
	local attempts = if clearLock then 3 else 1
	local ok = false
	for _ = 1, attempts do
		if states[player] ~= state or not state.ready or not state.saveEnabled then
			return false
		end
		if not state.dirty and not clearLock then
			return true
		end
		while state.saveInFlight do
			if states[player] ~= state then
				return false
			end
			task.wait(0.05)
		end
		if states[player] ~= state or not state.ready or not state.saveEnabled then
			return false
		end
		if not state.dirty and not clearLock then
			return true
		end
		local seen = state.revision
		state.lastSeen = os.time()
		local payload: Profile.Data = {
			cash = state.cash,
			rebirths = state.rebirths,
			owned = ownedList(state),
			loginDay = if state.loginDay > 0 then state.loginDay else nil,
			streak = if state.streak > 0 then state.streak else nil,
			lastSeen = state.lastSeen,
		}
		state.saveInFlight = true
		ok = Persistence.commit(userId, payload, clearLock)
		if states[player] ~= state then
			return ok
		end
		state.saveInFlight = false
		if ok and state.revision == seen then
			state.dirty = false
		elseif not ok and clearLock then
			warn(string.format("[Foundry] Save failed for %d.", userId))
		end
		if not ok or not state.dirty or not clearLock then
			break
		end
	end
	return ok
end

function PlayerData.mirror(player: Player)
	local state = states[player]
	if state == nil or not state.ready then
		return
	end
	mirror(player, state)
end

function PlayerData.pushSnapshot(player: Player, immediate: boolean)
	local state = states[player]
	if state == nil or not state.ready then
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
	if state == nil or not state.ready then
		return
	end
	local payout = cashValue * multiplierOf(state)
	if not finite(payout) or payout == 0 then
		return
	end
	local nextCash = clampCash(state.cash + payout)
	if nextCash ~= state.cash then
		state.cash = nextCash
		bump(state)
		mirror(player, state)
		PlayerData.pushSnapshot(player, false)
	end
end

function PlayerData.canRebirth(state: PlayerState): boolean
	return canRebirth(state)
end

function PlayerData.beltSpeed(state: PlayerState): number
	local best = BASE_BELT_SPEED
	for _, upgrade in ipairs(Catalog.list()) do
		if state.owned[upgrade.id] == true and upgrade.kind == "belt" then
			local speed = upgrade.beltSpeed
			if speed ~= nil and finite(speed) and speed > best then
				best = speed
			end
		end
	end
	return best
end

function PlayerData.defaultBeltSpeed(): number
	return BASE_BELT_SPEED
end

return PlayerData
