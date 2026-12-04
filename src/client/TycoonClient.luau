--!strict
-- Billboards and a highlight for the local player's next machine. No currency authority.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Format = require(ReplicatedStorage.Shared.Format)
local Theme = require(script.Parent:WaitForChild("Ui"):WaitForChild("Theme"))
local economy = require(ReplicatedStorage.Shared.Config.Economy) :: Contract.EconomyConfig

type PadVisual = {
	billboard: BillboardGui,
	nameLabel: TextLabel,
	costLabel: TextLabel,
	stroke: UIStroke,
}

type Entry = {
	id: string,
	displayName: string,
	cost: number,
	requires: { string },
}

local entries: { [string]: Entry } = {}
local order: { string } = {}
for _, upgrade in ipairs(economy.upgrades) do
	if entries[upgrade.id] == nil then
		entries[upgrade.id] = {
			id = upgrade.id,
			displayName = upgrade.displayName,
			cost = upgrade.cost,
			requires = upgrade.requires,
		}
		table.insert(order, upgrade.id)
	end
end

local mounted: { [Instance]: { RBXScriptConnection } } = {}
local visuals: { [Instance]: PadVisual } = {}
local started = false
local cash = 0

local TycoonClient = {}

local function readString(instance: Instance, name: string): string?
	local value = instance:GetAttribute(name)
	if typeof(value) == "string" then
		return value
	end
	return nil
end

local function priceText(amount: number): string
	if amount ~= amount or amount == math.huge or amount == -math.huge then
		return "?"
	end
	if amount <= 0 then
		return "Free"
	end
	return "$" .. Format.compact(amount)
end

local function isMine(pad: Instance): boolean
	local player = Players.LocalPlayer
	if player == nil then
		return false
	end
	return pad:GetAttribute(Contract.Attributes.OwnerUserId) == player.UserId
end

local function ownedIds(): { [string]: boolean }
	local owned: { [string]: boolean } = {}
	for pad in visuals do
		if isMine(pad) and pad:GetAttribute(Contract.Attributes.Owned) == true then
			local id = readString(pad, Contract.Attributes.UpgradeId)
			if id ~= nil then
				owned[id] = true
			end
		end
	end
	return owned
end

local function requirementsMet(requires: { string }, owned: { [string]: boolean }): boolean
	for _, id in requires do
		if owned[id] ~= true then
			return false
		end
	end
	return true
end

local function refresh(instance: Instance, owned: { [string]: boolean })
	local visual = visuals[instance]
	if visual == nil then
		return
	end
	local mine = isMine(instance)
	visual.billboard.Enabled = mine
	if not mine then
		visual.billboard.StudsOffset = Vector3.new(0, 3.2, 0)
		return
	end

	local upgradeId = readString(instance, Contract.Attributes.UpgradeId)
	local entry = if upgradeId ~= nil then entries[upgradeId] else nil
	visual.nameLabel.Text = if entry ~= nil then entry.displayName elseif upgradeId ~= nil then upgradeId else "Upgrade"

	if instance:GetAttribute(Contract.Attributes.Owned) == true then
		visual.costLabel.Text = "Owned"
		visual.costLabel.TextColor3 = Theme.Mint
		visual.stroke.Color = Theme.Mint
		return
	end

	local unlocked = entry == nil or requirementsMet(entry.requires, owned)
	if not unlocked then
		visual.costLabel.Text = "Locked"
		visual.costLabel.TextColor3 = Theme.Cream
		visual.stroke.Color = Theme.Charcoal
		return
	end

	local amount = if entry ~= nil then entry.cost else 0
	visual.costLabel.Text = priceText(amount)
	local affordable = amount <= cash
	visual.costLabel.TextColor3 = if affordable then Theme.Mint else Theme.Ember
	visual.stroke.Color = if affordable then Theme.Amber else Theme.Ember
end

local function refreshAll()
	local owned = ownedIds()
	for pad in visuals do
		refresh(pad, owned)
	end
end

local highlight = Instance.new("Highlight")
highlight.Name = "NextUpgrade"
highlight.FillTransparency = 0.62
highlight.OutlineTransparency = 0
highlight.DepthMode = Enum.HighlightDepthMode.Occluded
highlight.Enabled = false

local function refreshHighlight()
	local owned = ownedIds()
	local nextPad: Instance? = nil
	local nextAffordable = false
	for _, id in order do
		if owned[id] == true then
			continue
		end
		local entry = entries[id]
		if entry == nil or not requirementsMet(entry.requires, owned) then
			continue
		end
		for pad in visuals do
			if isMine(pad) and readString(pad, Contract.Attributes.UpgradeId) == id then
				nextPad = pad
				nextAffordable = entry.cost <= cash
				break
			end
		end
		break
	end

	if nextPad == nil then
		highlight.Adornee = nil
		highlight.Enabled = false
		return
	end
	highlight.Adornee = nextPad
	highlight.Enabled = true
	highlight.FillColor = if nextAffordable then Theme.Mint else Theme.Amber
	highlight.OutlineColor = if nextAffordable then Theme.Mint else Theme.Amber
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
	billboard.Size = UDim2.fromOffset(190, 68)
	billboard.StudsOffset = Vector3.new(0, 3.2, 0)
	billboard.AlwaysOnTop = false
	billboard.LightInfluence = 0
	billboard.MaxDistance = 110
	billboard.Adornee = pad
	billboard.Parent = pad

	local frame = Instance.new("Frame")
	frame.Name = "Plate"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Theme.Charcoal
	frame.BackgroundTransparency = 0.12
	frame.BorderSizePixel = 0
	frame.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.5
	stroke.Color = Theme.Amber
	stroke.Parent = frame

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = frame

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Name"
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.fromScale(1, 0.58)
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextScaled = true
	nameLabel.TextWrapped = true
	nameLabel.TextColor3 = Theme.Cream
	nameLabel.TextXAlignment = Enum.TextXAlignment.Center
	nameLabel.TextYAlignment = Enum.TextYAlignment.Center
	nameLabel.Parent = frame

	local costLabel = Instance.new("TextLabel")
	costLabel.Name = "Cost"
	costLabel.BackgroundTransparency = 1
	costLabel.Position = UDim2.fromScale(0, 0.58)
	costLabel.Size = UDim2.fromScale(1, 0.42)
	costLabel.Font = Enum.Font.GothamBold
	costLabel.TextScaled = true
	costLabel.TextWrapped = true
	costLabel.TextColor3 = Theme.Amber
	costLabel.TextXAlignment = Enum.TextXAlignment.Center
	costLabel.TextYAlignment = Enum.TextYAlignment.Center
	costLabel.Parent = frame

	visuals[pad] = {
		billboard = billboard,
		nameLabel = nameLabel,
		costLabel = costLabel,
		stroke = stroke,
	}

	local connections: { RBXScriptConnection } = {}
	local function bind(name: string)
		table.insert(
			connections,
			pad:GetAttributeChangedSignal(name):Connect(function()
				refreshAll()
				refreshHighlight()
			end)
		)
	end
	bind(Contract.Attributes.UpgradeId)
	bind(Contract.Attributes.Cost)
	bind(Contract.Attributes.Owned)
	bind(Contract.Attributes.OwnerUserId)
	mounted[pad] = connections
	refresh(pad, ownedIds())
end

local function watch(instance: Instance)
	if instance:IsA("BasePart") then
		mount(instance)
		refreshHighlight()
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
	if highlight.Adornee == instance then
		highlight.Adornee = nil
		highlight.Enabled = false
	end
	refreshHighlight()
end

function TycoonClient.start()
	if started then
		return
	end
	started = true

	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	highlight.Parent = workspace

	local function pullCash()
		local value = player:GetAttribute(Contract.Attributes.Cash)
		if typeof(value) == "number" then
			cash = value
		end
		refreshAll()
		refreshHighlight()
	end
	player:GetAttributeChangedSignal(Contract.Attributes.Cash):Connect(pullCash)
	pullCash()

	for _, instance in CollectionService:GetTagged(Contract.Tags.Pad) do
		watch(instance)
	end
	CollectionService:GetInstanceAddedSignal(Contract.Tags.Pad):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(Contract.Tags.Pad):Connect(unmount)

	task.spawn(function()
		local bobbing: BillboardGui? = nil
		while true do
			task.wait()
			local adornee = highlight.Adornee
			local visual = if adornee ~= nil then visuals[adornee] else nil
			if bobbing ~= nil and (visual == nil or bobbing ~= visual.billboard) then
				bobbing.StudsOffset = Vector3.new(0, 3.2, 0)
				bobbing = nil
			end
			if visual ~= nil then
				bobbing = visual.billboard
				local y = 3.35 + math.sin(os.clock() * 3) * 0.22
				visual.billboard.StudsOffset = Vector3.new(0, y, 0)
			end
		end
	end)
end

return TycoonClient
