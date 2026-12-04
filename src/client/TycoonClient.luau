--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local economy = require(ReplicatedStorage.Shared.Config.Economy) :: Contract.EconomyConfig

type PadVisual = {
	nameLabel: TextLabel,
	costLabel: TextLabel,
	stroke: UIStroke,
}

local namesById: { [string]: string } = {}
for _, upgrade in ipairs(economy.upgrades) do
	if namesById[upgrade.id] == nil then
		namesById[upgrade.id] = upgrade.displayName
	end
end

local mounted: { [Instance]: { RBXScriptConnection } } = {}
local visuals: { [Instance]: PadVisual } = {}
local started = false

local TycoonClient = {}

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

local function formatCost(amount: number): string
	if amount ~= amount or amount == math.huge or amount == -math.huge then
		return "?"
	end
	if amount == 0 then
		return "Free"
	end
	local sign = ""
	local absolute = amount
	if absolute < 0 then
		sign = "-"
		absolute = -absolute
	end
	local rounded = math.floor(absolute * 100 + 0.5) / 100
	local whole = math.floor(rounded)
	local fraction = math.floor((rounded - whole) * 100 + 0.5)
	local digits = tostring(whole)
	local withCommas = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if string.sub(withCommas, 1, 1) == "," then
		withCommas = string.sub(withCommas, 2)
	end
	if fraction > 0 then
		return string.format("%s$%s.%02d", sign, withCommas, fraction)
	end
	return string.format("%s$%s", sign, withCommas)
end

local function refresh(instance: Instance)
	local visual = visuals[instance]
	if visual == nil then
		return
	end
	local upgradeId = readString(instance, Contract.Attributes.UpgradeId)
	local displayName = "Upgrade"
	if upgradeId ~= nil then
		local known = namesById[upgradeId]
		displayName = if known ~= nil then known else upgradeId
	end
	visual.nameLabel.Text = displayName

	local owned = instance:GetAttribute(Contract.Attributes.Owned) == true
	if owned then
		visual.costLabel.Text = "Owned"
		visual.costLabel.TextColor3 = Color3.fromRGB(150, 220, 160)
		visual.stroke.Color = Color3.fromRGB(120, 180, 130)
		return
	end
	local cost = readNumber(instance, Contract.Attributes.Cost)
	visual.costLabel.Text = if cost ~= nil then formatCost(cost) else "?"
	visual.costLabel.TextColor3 = Color3.fromRGB(255, 196, 96)
	visual.stroke.Color = Color3.fromRGB(196, 154, 72)
end

local function mount(pad: BasePart)
	if mounted[pad] ~= nil then
		return
	end
	local existing = pad:FindFirstChild("UpgradeBillboard")
	if existing ~= nil then
		existing:Destroy()
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "UpgradeBillboard"
	billboard.Size = UDim2.fromOffset(180, 64)
	billboard.StudsOffset = Vector3.new(0, 4, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = 80
	billboard.Adornee = pad
	billboard.Parent = pad

	local frame = Instance.new("Frame")
	frame.Name = "Plate"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(22, 20, 18)
	frame.BackgroundTransparency = 0.18
	frame.BorderSizePixel = 0
	frame.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.5
	stroke.Color = Color3.fromRGB(196, 154, 72)
	stroke.Parent = frame

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.Parent = frame

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Name"
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.new(1, 0, 0.58, 0)
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextScaled = true
	nameLabel.TextWrapped = true
	nameLabel.TextColor3 = Color3.fromRGB(245, 240, 230)
	nameLabel.TextXAlignment = Enum.TextXAlignment.Center
	nameLabel.TextYAlignment = Enum.TextYAlignment.Center
	nameLabel.Parent = frame

	local costLabel = Instance.new("TextLabel")
	costLabel.Name = "Cost"
	costLabel.BackgroundTransparency = 1
	costLabel.Position = UDim2.new(0, 0, 0.58, 0)
	costLabel.Size = UDim2.new(1, 0, 0.42, 0)
	costLabel.Font = Enum.Font.Gotham
	costLabel.TextScaled = true
	costLabel.TextWrapped = true
	costLabel.TextColor3 = Color3.fromRGB(255, 196, 96)
	costLabel.TextXAlignment = Enum.TextXAlignment.Center
	costLabel.TextYAlignment = Enum.TextYAlignment.Center
	costLabel.Parent = frame

	visuals[pad] = {
		nameLabel = nameLabel,
		costLabel = costLabel,
		stroke = stroke,
	}

	local connections: { RBXScriptConnection } = {}
	local function bind(name: string)
		table.insert(connections, pad:GetAttributeChangedSignal(name):Connect(function()
			refresh(pad)
		end))
	end
	bind(Contract.Attributes.UpgradeId)
	bind(Contract.Attributes.Cost)
	bind(Contract.Attributes.Owned)
	mounted[pad] = connections
	refresh(pad)
end

local function watch(instance: Instance)
	if instance:IsA("BasePart") then
		mount(instance)
	end
end

local function unmount(instance: Instance)
	local connections = mounted[instance]
	if connections == nil then
		return
	end
	mounted[instance] = nil
	visuals[instance] = nil
	for _, connection in connections do
		connection:Disconnect()
	end
end

function TycoonClient.start()
	if started then
		return
	end
	started = true

	for _, instance in CollectionService:GetTagged(Contract.Tags.Pad) do
		watch(instance)
	end
	CollectionService:GetInstanceAddedSignal(Contract.Tags.Pad):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(Contract.Tags.Pad):Connect(unmount)
end

return TycoonClient
