--!strict

local Catalog = require(script.Parent:WaitForChild("Catalog"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local PlotWorld = require(script.Parent:WaitForChild("PlotWorld"))

local REASON_CASH = "Not enough cash yet."
local REASON_LOCKED = "Buy the earlier machines first."
local REASON_ID = "That machine isn't for sale."
local REASON_LOADING = "Still loading your foundry."
local ACTION_GAP = 0.12

local purchaseResult: RemoteEvent? = nil
local lastAction: { [Player]: number } = {}
local arrivals: { [Player]: RBXScriptConnection? } = {}

local Shop = {}

local function resultEvent(): RemoteEvent
	local event = purchaseResult
	if event == nil then
		error("Shop.init was not called")
	end
	return event
end

local function finite(value: number): boolean
	return value == value and value > -math.huge and value < math.huge
end

local function report(player: Player, upgradeId: string, ok: boolean, reason: string)
	if player.Parent == nil then
		return
	end
	resultEvent():FireClient(player, upgradeId, ok, reason)
end

local function cooling(player: Player): boolean
	local previous = lastAction[player]
	return previous ~= nil and os.clock() - previous < ACTION_GAP
end

local function note(player: Player)
	lastAction[player] = os.clock()
end

local function placeCharacter(player: Player, arrival: CFrame)
	local character = player.Character
	if character == nil then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	root.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
	root.CFrame = arrival
end

local function deliver(player: Player, arrival: CFrame)
	local previous = arrivals[player]
	if previous then
		previous:Disconnect()
		arrivals[player] = nil
	end
	placeCharacter(player, arrival)
	if player.Character ~= nil then
		return
	end
	local connection: RBXScriptConnection
	connection = player.CharacterAdded:Connect(function()
		connection:Disconnect()
		if arrivals[player] == connection then
			arrivals[player] = nil
		end
		task.defer(function()
			placeCharacter(player, arrival)
		end)
	end)
	arrivals[player] = connection
end

function Shop.init(result: RemoteEvent)
	purchaseResult = result
end

function Shop.forget(player: Player)
	lastAction[player] = nil
	local connection = arrivals[player]
	if connection then
		connection:Disconnect()
		arrivals[player] = nil
	end
end

function Shop.claim(player: Player, plotIndex: number)
	if player.Parent == nil then
		return
	end
	local state = PlayerData.get(player)
	if state == nil or state.plotIndex ~= nil then
		return
	end
	if not state.ready then
		state.pendingPlot = plotIndex
		return
	end
	local arrival = PlotWorld.assign(plotIndex, player)
	if arrival == nil then
		return
	end
	state.plotIndex = plotIndex
	PlotWorld.sync(plotIndex, state.owned)
	deliver(player, arrival)
	PlayerData.mirror(player)
	PlayerData.pushSnapshot(player, true)
end

function Shop.purchase(player: Player, upgradeId: any)
	if player.Parent == nil then
		return
	end
	local echoed = ""
	if typeof(upgradeId) == "string" then
		echoed = string.sub(upgradeId, 1, 100)
	end
	if typeof(upgradeId) ~= "string" or upgradeId == "" or #upgradeId > 100 then
		if cooling(player) then
			return
		end
		note(player)
		report(player, echoed, false, REASON_ID)
		return
	end

	local upgrade = Catalog.get(upgradeId)
	if upgrade == nil then
		if cooling(player) then
			return
		end
		note(player)
		report(player, upgradeId, false, REASON_ID)
		return
	end

	local state = PlayerData.get(player)
	if state == nil or not state.ready then
		report(player, upgradeId, false, REASON_LOADING)
		return
	end
	if state.plotIndex == nil then
		report(player, upgradeId, false, REASON_LOCKED)
		return
	end

	for _, requiredId in ipairs(upgrade.requires) do
		if state.owned[requiredId] ~= true then
			report(player, upgradeId, false, REASON_LOCKED)
			return
		end
	end

	if state.owned[upgradeId] == true then
		return
	end

	local cost = upgrade.cost
	if not finite(cost) or cost < 0 then
		report(player, upgradeId, false, REASON_LOCKED)
		return
	end
	if state.cash < cost then
		report(player, upgradeId, false, REASON_CASH)
		return
	end
	if cooling(player) then
		return
	end
	note(player)

	state.cash -= cost
	state.owned[upgradeId] = true
	PlayerData.mark(player)
	local plotIndex = state.plotIndex
	if plotIndex ~= nil then
		PlotWorld.sync(plotIndex, state.owned)
		PlotWorld.celebrate(plotIndex, upgradeId)
	end
	PlayerData.mirror(player)
	report(player, upgradeId, true, "")
	PlayerData.pushSnapshot(player, true)
end

function Shop.rebirth(player: Player)
	if player.Parent == nil then
		return
	end
	local state = PlayerData.get(player)
	if state == nil or not state.ready or not PlayerData.canRebirth(state) then
		return
	end
	if cooling(player) then
		return
	end
	note(player)

	local plotIndex = state.plotIndex
	local startingCash = Catalog.startingCash()
	if not finite(startingCash) or startingCash < 0 then
		startingCash = 0
	end
	state.cash = startingCash
	table.clear(state.owned)
	state.rebirths += 1
	PlayerData.mark(player)
	if plotIndex ~= nil then
		PlotWorld.haltProduction(plotIndex)
		PlotWorld.sync(plotIndex, state.owned)
	end
	PlayerData.mirror(player)
	PlayerData.pushSnapshot(player, true)
end

return Shop
