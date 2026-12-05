--!strict
-- Foundry phone UI. Ui.start is the entry the client script already calls.
-- Remotes are created by the server. This module only waits for them.
-- Each purchase pad also gets one price-and-purpose sign.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hud = require(script:WaitForChild("Hud"))
local Onboarding = require(script:WaitForChild("Onboarding"))
local PadLabels = require(script:WaitForChild("PadLabels"))
local Rebirth = require(script:WaitForChild("Rebirth"))
local Shop = require(script:WaitForChild("Shop"))
local Theme = require(script:WaitForChild("Theme"))

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local contractModule = sharedFolder:WaitForChild("Contract")
if not contractModule:IsA("ModuleScript") then
	error("Contract module missing")
end
local Contract = require(contractModule)
local PurchaseNotice = require(sharedFolder:WaitForChild("PurchaseNotice"))
local economyModule = sharedFolder:WaitForChild("Config"):WaitForChild("Economy")
if not economyModule:IsA("ModuleScript") then
	error("Economy module missing")
end
local Economy = require(economyModule)

local Ui = {}

local TOPBAR_CLEARANCE = 36
local BOTTOM_CLEARANCE = 12
local PHONE_COLUMN = 480
local SIDE_COLUMN = 380

local started = false

local function readNumber(player: Player, name: string): number?
	local value = player:GetAttribute(name)
	if typeof(value) == "number" then
		return value
	end
	return nil
end

local function trim(text: string): string
	return (string.gsub(text, "^%s*(.-)%s*$", "%1"))
end

local function expectRemote(folder: Instance, name: string): RemoteEvent
	local remote = folder:WaitForChild(name)
	if not remote:IsA("RemoteEvent") then
		error("Expected RemoteEvent " .. name)
	end
	return remote
end

function Ui.start()
	if started then
		return
	end
	started = true

	local player = Players.LocalPlayer
	if player == nil then
		error("Foundry UI must run on the client")
	end
	local playerGui = player:WaitForChild("PlayerGui")
	if not playerGui:IsA("PlayerGui") then
		error("PlayerGui missing")
	end

	PadLabels.start()

	local existing = playerGui:FindFirstChild("FoundryHud")
	if existing ~= nil then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FoundryHud"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.ScreenInsets = Enum.ScreenInsets.None
	screenGui.ClipToDeviceSafeArea = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.DisplayOrder = 15
	screenGui.Enabled = true

	local safe = Theme.frame(screenGui, {
		name = "SafeArea",
		size = UDim2.fromScale(1, 1),
		backgroundTransparency = 1,
		strokeTransparency = 1,
		padding = 0,
		clips = true,
		zIndex = 1,
	})

	local column = Theme.frame(safe, {
		name = "PhoneColumn",
		size = UDim2.fromScale(1, 1),
		backgroundTransparency = 1,
		strokeTransparency = 1,
		padding = 0,
		clips = true,
		zIndex = 1,
	})

	local state: Theme.Stats = {
		cash = 0,
		rebirths = 0,
		multiplier = 1,
		incomePerSecond = 0,
		owned = {},
		nextRebirthCost = 0,
		canRebirth = false,
		hasSnapshot = false,
	}

	local requestPurchaseRemote: RemoteEvent? = nil
	local requestRebirthRemote: RemoteEvent? = nil

	local hud: Hud.HudController
	local shop: Shop.ShopController
	local rebirth: Rebirth.RebirthController
	local onboarding: Onboarding.OnboardingController

	local function publish()
		hud.apply(state)
		shop.apply(state)
		rebirth.apply(state)
		onboarding.apply(state)
	end

	local function showFailure(message: string)
		hud.setBanner(message)
		shop.setStatus(message)
	end

	hud = Hud.mount(column, function()
		rebirth.close()
		shop.open()
	end, function()
		shop.close()
		rebirth.open()
	end)
	onboarding = Onboarding.mount(column)

	shop = Shop.mount(column, function(upgradeId: string)
		local remote = requestPurchaseRemote
		if remote == nil then
			showFailure("Shop is still connecting.")
			return
		end
		remote:FireServer(upgradeId)
	end)

	rebirth = Rebirth.mount(column, function()
		local remote = requestRebirthRemote
		if remote == nil then
			showFailure("Rebirth is still connecting.")
			return
		end
		remote:FireServer()
	end)

	local function pullAttributes()
		local cash = readNumber(player, Contract.Attributes.Cash)
		if cash ~= nil then
			state.cash = cash
		end
		local rebirths = readNumber(player, Contract.Attributes.Rebirths)
		if rebirths ~= nil then
			state.rebirths = rebirths
		end
		local multiplier = readNumber(player, Contract.Attributes.Multiplier)
		if multiplier ~= nil then
			state.multiplier = multiplier
		end
		local incomePerSecond = readNumber(player, Contract.Attributes.IncomePerSecond)
		if incomePerSecond ~= nil then
			state.incomePerSecond = incomePerSecond
		end
		publish()
	end

	local watched = {
		Contract.Attributes.Cash,
		Contract.Attributes.Rebirths,
		Contract.Attributes.Multiplier,
		Contract.Attributes.IncomePerSecond,
	}
	player.AttributeChanged:Connect(function(attributeName: string)
		for _, name in watched do
			if attributeName == name then
				pullAttributes()
				return
			end
		end
	end)

	local function layoutColumn()
		local bounds = safe.AbsoluteSize
		if bounds.X < 1 or bounds.Y < 1 then
			return
		end
		-- Keep the stats, shop, and rebirth stacked on the left. A centered column
		-- sits in the camera's view of the bays.
		column.AnchorPoint = Vector2.zero
		column.Position = UDim2.fromScale(0, 0)
		if bounds.X <= PHONE_COLUMN then
			column.Size = UDim2.fromScale(1, 1)
		else
			local width = math.min(SIDE_COLUMN, bounds.X - 48)
			if width < 280 then
				width = bounds.X
			end
			column.Size = UDim2.fromOffset(width, bounds.Y)
		end
	end

	local function applyInsets()
		local topLeft, bottomRight = GuiService:GetGuiInset()
		local top = math.max(topLeft.Y, TOPBAR_CLEARANCE)
		local bottom = math.max(bottomRight.Y, BOTTOM_CLEARANCE)
		local left = math.max(topLeft.X, 0)
		local right = math.max(bottomRight.X, 0)
		safe.Position = UDim2.fromOffset(left, top)
		safe.Size = UDim2.new(1, -(left + right), 1, -(top + bottom))
		layoutColumn()
	end

	safe:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutColumn)

	local cameraConnection: RBXScriptConnection? = nil
	local function watchCamera(camera: Camera)
		if cameraConnection ~= nil then
			cameraConnection:Disconnect()
			cameraConnection = nil
		end
		cameraConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(applyInsets)
	end

	local camera = workspace.CurrentCamera
	if camera ~= nil then
		watchCamera(camera)
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		local nextCamera = workspace.CurrentCamera
		if nextCamera ~= nil then
			watchCamera(nextCamera)
		end
		applyInsets()
	end)

	pullAttributes()
	applyInsets()
	screenGui.Parent = playerGui
	task.defer(applyInsets)
	task.delay(0.3, applyInsets)

	task.spawn(function()
		local remotesFolder = ReplicatedStorage:WaitForChild(Contract.RemotesFolderName)
		requestPurchaseRemote = expectRemote(remotesFolder, Contract.Remotes.RequestPurchase)
		requestRebirthRemote = expectRemote(remotesFolder, Contract.Remotes.RequestRebirth)
		local snapshotRemote = expectRemote(remotesFolder, Contract.Remotes.Snapshot)
		local purchaseResultRemote = expectRemote(remotesFolder, Contract.Remotes.PurchaseResult)

		snapshotRemote.OnClientEvent:Connect(function(payload: any)
			if typeof(payload) ~= "table" then
				return
			end
			local record = payload :: { [string]: any }
			if typeof(record.cash) ~= "number" or typeof(record.owned) ~= "table" then
				return
			end
			state.cash = record.cash
			if typeof(record.rebirths) == "number" then
				state.rebirths = record.rebirths
			end
			if typeof(record.multiplier) == "number" then
				state.multiplier = record.multiplier
			end
			if typeof(record.incomePerSecond) == "number" then
				state.incomePerSecond = record.incomePerSecond
			end
			if typeof(record.nextRebirthCost) == "number" then
				state.nextRebirthCost = record.nextRebirthCost
			end
			if typeof(record.canRebirth) == "boolean" then
				state.canRebirth = record.canRebirth
			end
			local owned: { [string]: boolean } = {}
			for key, value in record.owned :: { [any]: any } do
				if typeof(key) == "string" and value == true then
					owned[key] = true
				end
			end
			state.owned = owned
			state.hasSnapshot = true
			publish()
			local parts: { string } = {}
			if typeof(record.loginReward) == "number" and record.loginReward > 0 then
				local streak = if typeof(record.loginStreak) == "number" then record.loginStreak else 1
				table.insert(
					parts,
					"Day " .. tostring(math.floor(streak)) .. " login: +$" .. Theme.formatAmount(record.loginReward)
				)
			end
			if typeof(record.offlineCash) == "number" and record.offlineCash > 0 then
				table.insert(parts, "While you were away: +$" .. Theme.formatAmount(record.offlineCash))
			end
			if #parts > 0 then
				hud.setBanner(table.concat(parts, "   "))
			end
		end)

		purchaseResultRemote.OnClientEvent:Connect(function(upgradeId: any, ok: any, reason: any)
			if typeof(ok) ~= "boolean" then
				return
			end
			if ok then
				local line = PurchaseNotice.line(upgradeId, Economy.upgrades)
				hud.setBanner(line, "good")
				shop.setStatus(line, "good")
				return
			end
			local message = "Purchase failed."
			if typeof(reason) == "string" then
				local cleaned = trim(reason)
				if cleaned ~= "" then
					message = cleaned
				elseif typeof(upgradeId) == "string" and upgradeId ~= "" then
					message = "Could not buy " .. upgradeId .. "."
				end
			elseif typeof(upgradeId) == "string" and upgradeId ~= "" then
				message = "Could not buy " .. upgradeId .. "."
			end
			if #message > 140 then
				message = string.sub(message, 1, 137) .. "..."
			end
			showFailure(message)
		end)
	end)
end

return Ui
