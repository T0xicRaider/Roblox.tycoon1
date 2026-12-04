--!strict

local Catalog = require(script.Parent:WaitForChild("Catalog"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local PlotWorld = require(script.Parent:WaitForChild("PlotWorld"))

local REASON_CASH = "not enough cash"
local REASON_LOCKED = "locked"
local REASON_OWNED = "already owned"
local REASON_ID = "bad id"

local purchaseResult: RemoteEvent? = nil

local Shop = {}

local function resultEvent(): RemoteEvent
	local event = purchaseResult
	if event == nil then
		error("Shop.init was not called")
	end
	return event
end

local function report(player: Player, upgradeId: string, ok: boolean, reason: string)
	if player.Parent == nil then
		return
	end
	resultEvent():FireClient(player, upgradeId, ok, reason)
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

function Shop.init(result: RemoteEvent)
	purchaseResult = result
end

function Shop.claim(player: Player, plotIndex: number)
	if player.Parent == nil then
		return
	end
	local state = PlayerData.get(player)
	if state == nil or state.plotIndex ~= nil then
		return
	end
	local arrival = PlotWorld.assign(plotIndex, player)
	if arrival == nil then
		return
	end
	state.plotIndex = plotIndex
	PlotWorld.sync(plotIndex, state.owned)
	placeCharacter(player, arrival)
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
		report(player, echoed, false, REASON_ID)
		return
	end

	local upgrade = Catalog.get(upgradeId)
	if upgrade == nil then
		report(player, upgradeId, false, REASON_ID)
		return
	end

	local state = PlayerData.get(player)
	if state == nil or state.plotIndex == nil then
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
		report(player, upgradeId, false, REASON_OWNED)
		return
	end

	local cost = upgrade.cost
	if cost ~= cost or cost == math.huge or cost == -math.huge then
		report(player, upgradeId, false, REASON_LOCKED)
		return
	end
	if state.cash < cost then
		report(player, upgradeId, false, REASON_CASH)
		return
	end

	state.cash -= cost
	state.owned[upgradeId] = true
	local plotIndex = state.plotIndex
	if plotIndex ~= nil then
		PlotWorld.sync(plotIndex, state.owned)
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
	if state == nil or not PlayerData.canRebirth(state) then
		return
	end

	local plotIndex = state.plotIndex
	local startingCash = Catalog.startingCash()
	if startingCash ~= startingCash or startingCash == math.huge or startingCash == -math.huge then
		startingCash = 0
	end
	state.cash = startingCash
	table.clear(state.owned)
	state.rebirths += 1
	if plotIndex ~= nil then
		PlotWorld.haltProduction(plotIndex)
		PlotWorld.sync(plotIndex, state.owned)
	end
	PlayerData.mirror(player)
	PlayerData.pushSnapshot(player, true)
end

return Shop
