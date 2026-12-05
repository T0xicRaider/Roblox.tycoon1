--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Catalog = require(script.Parent:WaitForChild("Catalog"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local PlotWorld = require(script.Parent:WaitForChild("PlotWorld"))
local Remotes = require(script.Parent:WaitForChild("Remotes"))
local Shop = require(script.Parent:WaitForChild("Shop"))

local TycoonServer = {}

local started = false
-- Default Roblox walk speed is 16. The bays are wider, so this is 8% faster.
local WALK_SPEED = 17.3

local function setWalkSpeed(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid ~= nil and humanoid:IsA("Humanoid") then
		humanoid.WalkSpeed = WALK_SPEED
	end
end

local function onPlayerAdded(player: Player)
	PlayerData.add(player)
	player.CharacterAdded:Connect(setWalkSpeed)
	if player.Character ~= nil then
		setWalkSpeed(player.Character)
	end
end

local function onPlayerRemoving(player: Player)
	PlayerData.save(player, true)
	local state = PlayerData.get(player)
	if state ~= nil and state.plotIndex ~= nil then
		PlotWorld.release(state.plotIndex)
	end
	PlotWorld.forgetPlayer(player)
	Shop.forget(player)
	PlayerData.remove(player)
end

function TycoonServer.start()
	if started then
		return
	end
	started = true

	local economy = require(ReplicatedStorage.Shared.Config.Economy) :: Contract.EconomyConfig
	Catalog.init(economy)

	local remotes = Remotes.create(ReplicatedStorage)
	PlayerData.init(remotes.snapshot)
	Shop.init(remotes.purchaseResult)
	PlayerData.setOnReady(function(player: Player)
		local state = PlayerData.get(player)
		if state == nil or state.plotIndex ~= nil or state.pendingPlot == nil then
			return
		end
		local plotIndex = state.pendingPlot
		state.pendingPlot = nil
		Shop.claim(player, plotIndex)
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end

	remotes.requestPurchase.OnServerEvent:Connect(function(player: Player, upgradeId: any)
		Shop.purchase(player, upgradeId)
	end)
	remotes.requestRebirth.OnServerEvent:Connect(function(player: Player)
		Shop.rebirth(player)
	end)

	PlotWorld.build({
		onClaim = Shop.claim,
		onPurchase = Shop.purchase,
		onCollected = PlayerData.addPartValue,
		isOwned = function(player: Player, upgradeId: string): boolean
			local state = PlayerData.get(player)
			return state ~= nil and state.owned[upgradeId] == true
		end,
		beltSpeed = function(player: Player): number
			local state = PlayerData.get(player)
			if state == nil then
				return PlayerData.defaultBeltSpeed()
			end
			return PlayerData.beltSpeed(state)
		end,
	})
end

return TycoonServer
