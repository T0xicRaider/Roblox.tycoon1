--!strict
-- Floating price and purpose above each plot purchase pad.
-- The sign follows the pad, so another lane can move droppers without this module.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent:WaitForChild("Theme"))

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local contractModule = sharedFolder:WaitForChild("Contract")
local configFolder = sharedFolder:WaitForChild("Config")
local economyModule = configFolder:WaitForChild("Economy")
if not contractModule:IsA("ModuleScript") then
	error("Contract module missing")
end
if not economyModule:IsA("ModuleScript") then
	error("Economy module missing")
end

local Contract = require(contractModule)
local Economy = require(economyModule)

local PadLabels = {}

type Info = {
	displayName: string,
	description: string,
	kind: string,
	cost: number,
}

type Sign = {
	plate: Frame,
	priceLabel: TextLabel,
	nameLabel: TextLabel,
	purposeLabel: TextLabel,
}

local SIGN_NAME = "PurchaseSign"
local OLDER_PLATE = "UpgradeBillboard"
local SIGN_WIDTH = 236
local SIGN_HEIGHT = 124
local SIGN_DISTANCE = 22
local SIGN_LIFT = 3.6

local started = false
local infoById: { [string]: Info } = {}
local signs: { [Instance]: Sign } = {}
local mounted: { [Instance]: { RBXScriptConnection } } = {}

for _, upgrade in Economy.upgrades do
	if typeof(upgrade.id) == "string" and infoById[upgrade.id] == nil then
		infoById[upgrade.id] = {
			displayName = upgrade.displayName,
			description = upgrade.description,
			kind = upgrade.kind,
			cost = upgrade.cost,
		}
	end
end

local function kindLabel(kind: string): string
	if kind == "dropper" then
		return "Dropper"
	elseif kind == "belt" then
		return "Belt"
	elseif kind == "upgrader" then
		return "Upgrader"
	elseif kind == "collector" then
		return "Collector"
	elseif kind == "floor" then
		return "Floor"
	end
	return "Upgrade"
end

local function readString(instance: Instance, name: string): string?
	local value = instance:GetAttribute(name)
	if typeof(value) == "string" then
		return value
	end
	return nil
end

local function readNumber(instance: Instance, name: string): number?
	local value = instance:GetAttribute(name)
	if typeof(value) == "number" then
		return value
	end
	return nil
end

local function localCash(): number?
	local player = Players.LocalPlayer
	if player == nil then
		return nil
	end
	return readNumber(player, Contract.Attributes.Cash)
end

local function priceText(cost: number?, owned: boolean): string
	if owned then
		return "Owned"
	end
	if cost == nil or cost ~= cost or cost == math.huge or cost == -math.huge then
		return "?"
	end
	if cost == 0 then
		return "Free"
	end
	return "$" .. Theme.formatAmount(cost)
end

local function purposeText(info: Info?): string
	if info == nil then
		return "Upgrade"
	end
	if info.description ~= "" then
		return info.description
	end
	return kindLabel(info.kind)
end

local function nameText(info: Info?, upgradeId: string?): string
	if info ~= nil and info.displayName ~= "" then
		return info.displayName
	end
	if upgradeId ~= nil and upgradeId ~= "" then
		return upgradeId
	end
	return "Upgrade"
end

local function quietOlderPlate(pad: Instance)
	-- The world client also mounts a name-and-cost plate. This sign already
	-- shows the price, the name, and what the upgrade is for.
	local older = pad:FindFirstChild(OLDER_PLATE)
	if older ~= nil and older:IsA("BillboardGui") then
		older.Enabled = false
	end
end

local function paint(sign: Sign, owned: boolean, affordable: boolean)
	if owned then
		sign.priceLabel.TextColor3 = Theme.Cream
		sign.plate.BackgroundColor3 = Theme.Owned
		Theme.setStroke(sign.plate, Theme.Cream, 2)
		return
	end
	sign.plate.BackgroundColor3 = Theme.Charcoal
	Theme.setStroke(sign.plate, Theme.Amber, 2)
	if affordable then
		sign.priceLabel.TextColor3 = Theme.Amber
	else
		sign.priceLabel.TextColor3 = Theme.Cream
	end
end

local function refresh(pad: Instance)
	local sign = signs[pad]
	if sign == nil then
		return
	end
	quietOlderPlate(pad)

	local upgradeId = readString(pad, Contract.Attributes.UpgradeId)
	local info: Info? = nil
	if upgradeId ~= nil then
		info = infoById[upgradeId]
	end
	local owned = pad:GetAttribute(Contract.Attributes.Owned) == true
	local cost = readNumber(pad, Contract.Attributes.Cost)
	if cost == nil and info ~= nil then
		cost = info.cost
	end
	local cash = localCash()
	local affordable = false
	if not owned and cost ~= nil then
		if cash == nil or cash >= cost then
			affordable = true
		end
	end

	sign.priceLabel.Text = priceText(cost, owned)
	sign.nameLabel.Text = nameText(info, upgradeId)
	sign.purposeLabel.Text = purposeText(info)
	paint(sign, owned, affordable)
end

local function refreshAll()
	for pad in signs do
		refresh(pad)
	end
end

local function createLabel(
	parent: Frame,
	name: string,
	textSize: number,
	height: number,
	layoutOrder: number,
	wrapped: boolean
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.Text = ""
	label.TextSize = textSize
	label.TextColor3 = Theme.Cream
	label.TextStrokeTransparency = 1
	label.TextScaled = false
	label.TextWrapped = wrapped
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = if wrapped then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center
	label.Size = UDim2.new(1, 0, 0, height)
	label.LayoutOrder = layoutOrder
	label.RichText = false
	label.AutoLocalize = false
	label.ZIndex = 2
	if not wrapped then
		label.TextTruncate = Enum.TextTruncate.AtEnd
	end

	local cap = Instance.new("UITextSizeConstraint")
	cap.MinTextSize = 14
	cap.MaxTextSize = textSize
	cap.Parent = label

	label.Parent = parent
	return label
end

local function unmount(instance: Instance)
	local connections = mounted[instance]
	if connections == nil then
		return
	end
	mounted[instance] = nil
	signs[instance] = nil
	for _, connection in connections do
		connection:Disconnect()
	end
	local sign = instance:FindFirstChild(SIGN_NAME)
	if sign ~= nil then
		sign:Destroy()
	end
end

local function mount(pad: BasePart)
	if mounted[pad] ~= nil then
		return
	end

	local leftover = pad:FindFirstChild(SIGN_NAME)
	if leftover ~= nil then
		leftover:Destroy()
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = SIGN_NAME
	billboard.Size = UDim2.fromOffset(SIGN_WIDTH, SIGN_HEIGHT)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, SIGN_LIFT, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = SIGN_DISTANCE
	billboard.ResetOnSpawn = false
	billboard.Active = false
	billboard.Adornee = pad
	billboard.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.Size = UDim2.fromScale(1, 1)
	plate.BackgroundColor3 = Theme.Charcoal
	plate.BackgroundTransparency = 0.12
	plate.BorderSizePixel = 0
	plate.ClipsDescendants = true
	plate.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = plate

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = Theme.Amber
	stroke.Thickness = 2
	stroke.Parent = plate

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = plate

	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Top
	list.Padding = UDim.new(0, 2)
	list.Parent = plate

	local sign: Sign = {
		plate = plate,
		priceLabel = createLabel(plate, "Price", 18, 24, 1, false),
		nameLabel = createLabel(plate, "Name", 16, 22, 2, false),
		purposeLabel = createLabel(plate, "Purpose", 14, 54, 3, true),
	}
	signs[pad] = sign

	local connections: { RBXScriptConnection } = {}
	local function bind(name: string)
		table.insert(
			connections,
			pad:GetAttributeChangedSignal(name):Connect(function()
				refresh(pad)
			end)
		)
	end
	bind(Contract.Attributes.UpgradeId)
	bind(Contract.Attributes.Cost)
	bind(Contract.Attributes.Owned)
	table.insert(
		connections,
		pad.ChildAdded:Connect(function(child: Instance)
			if child.Name == OLDER_PLATE then
				quietOlderPlate(pad)
			end
		end)
	)
	table.insert(
		connections,
		pad.Destroying:Connect(function()
			unmount(pad)
		end)
	)
	mounted[pad] = connections

	refresh(pad)
	billboard.Parent = pad
end

local function watch(instance: Instance)
	if instance:IsA("BasePart") then
		mount(instance)
	end
end

function PadLabels.start()
	if started then
		return
	end
	started = true

	local player = Players.LocalPlayer
	if player ~= nil then
		player.AttributeChanged:Connect(function(attributeName: string)
			if attributeName == Contract.Attributes.Cash then
				refreshAll()
			end
		end)
	end

	for _, instance in CollectionService:GetTagged(Contract.Tags.Pad) do
		watch(instance)
	end
	CollectionService:GetInstanceAddedSignal(Contract.Tags.Pad):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(Contract.Tags.Pad):Connect(unmount)
end

return PadLabels
