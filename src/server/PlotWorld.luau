--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Contract = require(game:GetService("ReplicatedStorage").Shared.Contract)
local Catalog = require(script.Parent:WaitForChild("Catalog"))

local PLOT_WIDTH = 54
local PLOT_GAP = 16
local PAD_COLUMNS = 2
local PAD_PITCH = 7.5
local BELT_X = 15
local BELT_HALF_WIDTH = 3
local FLOOR_TOP = 1
local PAD_HEIGHT = 0.7
local PAD_CENTER_Y = FLOOR_TOP + PAD_HEIGHT / 2
local BELT_HEIGHT = 1
local BELT_TOP = FLOOR_TOP + BELT_HEIGHT
local INGOT_SIZE = 1.3
local INGOT_Y = BELT_TOP + INGOT_SIZE / 2 + 0.15
local STRIPE_Y = BELT_TOP + 0.08
local IDLE_BELT_SPEED = 3
local MAX_DROPS = 300
local TOUCH_COOLDOWN = 0.5
local CASH_VALUE = "CashValue"

local COLOR_FLOOR = Color3.fromRGB(58, 60, 64)
local COLOR_FLOOR_ALT = Color3.fromRGB(70, 72, 76)
local COLOR_WALL = Color3.fromRGB(40, 41, 44)
local COLOR_METAL = Color3.fromRGB(88, 90, 96)
local COLOR_DARK = Color3.fromRGB(28, 29, 32)
local COLOR_RAIL = Color3.fromRGB(214, 168, 54)
local COLOR_CLAIM = Color3.fromRGB(230, 154, 42)
local COLOR_MOLTEN = Color3.fromRGB(255, 118, 46)
local COLOR_COPPER = Color3.fromRGB(168, 104, 62)
local COLOR_INACTIVE = Color3.fromRGB(46, 47, 51)
local COLOR_OWNED = Color3.fromRGB(108, 158, 96)
local COLOR_APRON = Color3.fromRGB(48, 49, 52)

local PAD_COLOR: { [Contract.UpgradeKind]: Color3 } = {
	dropper = Color3.fromRGB(184, 112, 64),
	belt = Color3.fromRGB(196, 164, 72),
	upgrader = Color3.fromRGB(70, 150, 162),
	collector = Color3.fromRGB(78, 140, 104),
	floor = Color3.fromRGB(128, 130, 136),
}

export type WorldHooks = {
	onClaim: (player: Player, plotIndex: number) -> (),
	onPurchase: (player: Player, upgradeId: string) -> (),
	onCollected: (player: Player, cashValue: number) -> (),
	isOwned: (player: Player, upgradeId: string) -> boolean,
	beltSpeed: (player: Player) -> number,
}

type Gate = {
	id: string,
	z: number,
	multiplier: number,
}

type Layout = {
	depth: number,
	beltStartZ: number,
	collectorFrontZ: number,
	collectorCenterZ: number,
	gates: { Gate },
	padSlot: { [string]: Vector3 },
	dropperSlot: { [string]: Vector3 },
	dropperLane: { [string]: number },
	beltSlotZ: { [string]: number },
	floorSlot: { [string]: Vector3 },
	collectorSlot: { [string]: Vector3 },
}

type Drop = {
	part: Part,
	x: number,
	y: number,
	z: number,
	cashValue: number,
	born: number,
	applied: { [string]: boolean },
}

type Plot = {
	index: number,
	originX: number,
	owner: Player?,
	model: Model,
	claimPad: BasePart,
	claimLabels: { TextLabel },
	pads: { [string]: BasePart },
	machines: { [string]: Model },
	machinesFolder: Folder,
	dropsFolder: Folder,
	drops: { Drop },
	belt: BasePart,
	collector: BasePart,
	stripes: { BasePart },
	dropperToken: { [string]: number },
	tokenSerial: number,
	layout: Layout,
}

local plots: { Plot } = {}
local touchReady: { [BasePart]: { [Player]: number } } = {}
local activeHooks: WorldHooks? = nil
local built = false

local PlotWorld = {}

local function finite(value: number): boolean
	return value == value and value > -math.huge and value < math.huge
end

local function allowTouch(part: BasePart, player: Player): boolean
	local byPlayer = touchReady[part]
	if byPlayer == nil then
		byPlayer = {}
		touchReady[part] = byPlayer
	end
	local now = os.clock()
	local readyAt = byPlayer[player]
	if readyAt ~= nil and now < readyAt then
		return false
	end
	byPlayer[player] = now + TOUCH_COOLDOWN
	return true
end

local function playerFromHit(hit: BasePart): Player?
	local current: Instance? = hit
	while current ~= nil do
		if current:IsA("Model") then
			local humanoid = current:FindFirstChildOfClass("Humanoid")
			if humanoid ~= nil and humanoid:IsA("Humanoid") and humanoid.Health > 0 then
				return Players:GetPlayerFromCharacter(current)
			end
		end
		current = current.Parent
	end
	return nil
end

local function createPart(
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Locked = true
	part.Size = size
	part.Position = position
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = true
	part.CanTouch = false
	part.Parent = parent
	return part
end

local function markPurchased(part: BasePart, upgrade: Contract.UpgradeConfig, owner: Player?)
	local attributes = Contract.Attributes
	part:SetAttribute(attributes.UpgradeId, upgrade.id)
	part:SetAttribute(attributes.OwnerUserId, if owner ~= nil then owner.UserId else 0)
	part:SetAttribute(attributes.Cost, upgrade.cost)
	part:SetAttribute(attributes.Owned, true)
end

local function kindOf(id: string): Contract.UpgradeKind
	local upgrade = Catalog.get(id)
	if upgrade == nil then
		return "floor"
	end
	return upgrade.kind
end

local function stylePad(pad: BasePart, plotOwned: boolean, upgradeOwned: boolean)
	if not plotOwned then
		pad.Color = COLOR_INACTIVE
		pad.Material = Enum.Material.SmoothPlastic
		pad.Transparency = 0.4
		return
	end
	pad.Transparency = 0
	if upgradeOwned then
		pad.Color = COLOR_OWNED
		pad.Material = Enum.Material.DiamondPlate
		return
	end
	local id = pad:GetAttribute(Contract.Attributes.UpgradeId)
	local kind: Contract.UpgradeKind = "floor"
	if typeof(id) == "string" then
		kind = kindOf(id)
	end
	pad.Color = PAD_COLOR[kind]
	pad.Material = Enum.Material.Metal
end

local function setClaimText(plot: Plot, text: string)
	for _, label in plot.claimLabels do
		label.Text = text
	end
end

local function setLineOwner(plot: Plot, userId: number)
	local attribute = Contract.Attributes.OwnerUserId
	plot.model:SetAttribute(attribute, userId)
	plot.belt:SetAttribute(attribute, userId)
	plot.collector:SetAttribute(attribute, userId)
	plot.claimPad:SetAttribute(attribute, userId)
end

local function clearDrops(plot: Plot)
	for _, drop in plot.drops do
		drop.part:Destroy()
	end
	table.clear(plot.drops)
end

local function measure(upgrades: { Contract.UpgradeConfig }): Layout
	local dropperCount = 0
	local upgraderCount = 0
	local beltCount = 0
	for _, upgrade in ipairs(upgrades) do
		if upgrade.kind == "dropper" then
			dropperCount += 1
		elseif upgrade.kind == "upgrader" then
			upgraderCount += 1
		elseif upgrade.kind == "belt" then
			beltCount += 1
		end
	end

	local padRows = math.max(1, math.ceil(math.max(#upgrades, 1) / PAD_COLUMNS))
	local dropperRows = math.max(1, math.ceil(math.max(dropperCount, 1) / 3))
	local head = 14 + dropperRows * 4.6
	local beltRun = 28 + math.max(upgraderCount, 1) * 6
	local padDepth = 26 + padRows * PAD_PITCH
	local depth = math.max(96, padDepth, head + beltRun + 16)
	local front = -depth / 2
	local beltStartZ = front + head
	local collectorCenterZ = depth / 2 - 10
	local collectorFrontZ = collectorCenterZ - 3
	if collectorFrontZ < beltStartZ + 16 then
		collectorCenterZ = beltStartZ + 19
		collectorFrontZ = collectorCenterZ - 3
	end

	local gates: { Gate } = {}
	local upgraderIndex = 0
	local spanStart = beltStartZ + 5
	local spanEnd = collectorFrontZ - 5
	if spanEnd < spanStart then
		spanEnd = spanStart
	end
	local padSlot: { [string]: Vector3 } = {}
	local dropperSlot: { [string]: Vector3 } = {}
	local dropperLane: { [string]: number } = {}
	local beltSlotZ: { [string]: number } = {}
	local floorSlot: { [string]: Vector3 } = {}
	local collectorSlot: { [string]: Vector3 } = {}
	local lanes = { -1.15, 0, 1.15 }
	local seenDroppers = 0
	local seenBelts = 0
	local seenFloors = 0
	local seenCollectors = 0

	for index, upgrade in ipairs(upgrades) do
		local column = (index - 1) % PAD_COLUMNS
		local row = math.floor((index - 1) / PAD_COLUMNS)
		padSlot[upgrade.id] = Vector3.new(-17 + column * 8, PAD_CENTER_Y, front + 17 + row * PAD_PITCH)

		if upgrade.kind == "dropper" then
			seenDroppers += 1
			local dropColumn = (seenDroppers - 1) % 3
			local dropRow = math.floor((seenDroppers - 1) / 3)
			dropperSlot[upgrade.id] = Vector3.new(5.5 + dropColumn * 3.5, FLOOR_TOP + 1.1, front + 12 + dropRow * 4.6)
			local lane = lanes[dropColumn + 1]
			dropperLane[upgrade.id] = if lane ~= nil then lane else 0
		elseif upgrade.kind == "upgrader" then
			upgraderIndex += 1
			local alpha = upgraderIndex / (upgraderCount + 1)
			local z = spanStart + (spanEnd - spanStart) * alpha
			local multiplier = upgrade.valueMultiplier
			if multiplier == nil or not finite(multiplier) then
				multiplier = 1
			end
			table.insert(gates, { id = upgrade.id, z = z, multiplier = multiplier })
		elseif upgrade.kind == "belt" then
			seenBelts += 1
			local alpha = seenBelts / (beltCount + 1)
			beltSlotZ[upgrade.id] = beltStartZ + (collectorFrontZ - beltStartZ) * alpha
		elseif upgrade.kind == "floor" then
			seenFloors += 1
			local floorColumn = (seenFloors - 1) % 2
			local floorRow = math.floor((seenFloors - 1) / 2)
			floorSlot[upgrade.id] = Vector3.new(22 + floorColumn * 0.2, FLOOR_TOP + 0.2, beltStartZ + 4 + floorRow * 7)
		elseif upgrade.kind == "collector" then
			seenCollectors += 1
			collectorSlot[upgrade.id] = Vector3.new(22, FLOOR_TOP + 1.6, collectorCenterZ + (seenCollectors - 1) * 0.4)
		end
	end

	return {
		depth = depth,
		beltStartZ = beltStartZ,
		collectorFrontZ = collectorFrontZ,
		collectorCenterZ = collectorCenterZ,
		gates = gates,
		padSlot = padSlot,
		dropperSlot = dropperSlot,
		dropperLane = dropperLane,
		beltSlotZ = beltSlotZ,
		floorSlot = floorSlot,
		collectorSlot = collectorSlot,
	}
end

local function addClaimLabel(pad: BasePart, face: Enum.NormalId): TextLabel
	local surface = Instance.new("SurfaceGui")
	surface.Name = "ClaimGui"
	surface.Face = face
	surface.CanvasSize = Vector2.new(280, 280)
	surface.LightInfluence = 0
	surface.Parent = pad
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextWrapped = true
	label.TextColor3 = Color3.fromRGB(28, 20, 12)
	label.Text = ""
	label.Parent = surface
	return label
end

local function connectClaim(plot: Plot)
	plot.claimPad.Touched:Connect(function(hit: BasePart)
		local player = playerFromHit(hit)
		if player == nil or plot.owner ~= nil then
			return
		end
		if not allowTouch(plot.claimPad, player) then
			return
		end
		local hooks = activeHooks
		if hooks == nil then
			return
		end
		hooks.onClaim(player, plot.index)
	end)
end

local function connectPad(plot: Plot, pad: BasePart, upgradeId: string)
	pad.Touched:Connect(function(hit: BasePart)
		local player = playerFromHit(hit)
		if player == nil or plot.owner ~= player then
			return
		end
		if not allowTouch(pad, player) then
			return
		end
		local hooks = activeHooks
		if hooks == nil then
			return
		end
		hooks.onPurchase(player, upgradeId)
	end)
end

local function buildDropper(plot: Plot, upgrade: Contract.UpgradeConfig, slot: Vector3): Model
	local model = Instance.new("Model")
	model.Name = upgrade.id
	local base = createPart(
		"Dropper",
		Vector3.new(3.2, 2.2, 3.2),
		Vector3.new(plot.originX + slot.X, slot.Y, slot.Z),
		COLOR_COPPER,
		Enum.Material.CorrodedMetal,
		model
	)
	markPurchased(base, upgrade, plot.owner)
	CollectionService:AddTag(base, Contract.Tags.Dropper)
	createPart(
		"Furnace",
		Vector3.new(2.3, 2.3, 2.3),
		base.Position + Vector3.new(0, 2, 0),
		COLOR_DARK,
		Enum.Material.Metal,
		model
	)
	local mouth = createPart(
		"Mouth",
		Vector3.new(1.2, 0.35, 1.2),
		base.Position + Vector3.new(0, 3.2, 0),
		COLOR_MOLTEN,
		Enum.Material.Neon,
		model
	)
	mouth.CanCollide = false
	local chute = createPart(
		"Chute",
		Vector3.new(1.2, 0.35, 2.4),
		base.Position + Vector3.new(0.2, 0.4, 2.2),
		COLOR_METAL,
		Enum.Material.Metal,
		model
	)
	chute.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color = COLOR_MOLTEN
	light.Range = 10
	light.Brightness = 1.1
	light.Parent = mouth
	model.PrimaryPart = base
	model.Parent = plot.machinesFolder
	return model
end

local function buildUpgrader(plot: Plot, upgrade: Contract.UpgradeConfig, z: number): Model
	local model = Instance.new("Model")
	model.Name = upgrade.id
	local x = plot.originX + BELT_X
	local left = createPart(
		"Post",
		Vector3.new(0.8, 4, 0.8),
		Vector3.new(x - 3.6, FLOOR_TOP + 2, z),
		COLOR_METAL,
		Enum.Material.Metal,
		model
	)
	createPart(
		"Post",
		Vector3.new(0.8, 4, 0.8),
		Vector3.new(x + 3.6, FLOOR_TOP + 2, z),
		COLOR_METAL,
		Enum.Material.Metal,
		model
	)
	local beam = createPart(
		"Upgrader",
		Vector3.new(8, 0.6, 0.9),
		Vector3.new(x, FLOOR_TOP + 4.2, z),
		PAD_COLOR.upgrader,
		Enum.Material.Metal,
		model
	)
	beam.CanCollide = false
	markPurchased(beam, upgrade, plot.owner)
	local coil = createPart(
		"Coil",
		Vector3.new(3.4, 0.35, 0.35),
		Vector3.new(x, FLOOR_TOP + 3.6, z),
		PAD_COLOR.upgrader,
		Enum.Material.Neon,
		model
	)
	coil.CanCollide = false
	model.PrimaryPart = beam
	model.Parent = plot.machinesFolder
	left.Parent = model
	return model
end

local function buildBeltUpgrade(plot: Plot, upgrade: Contract.UpgradeConfig, z: number): Model
	local model = Instance.new("Model")
	model.Name = upgrade.id
	local roller = createPart(
		"Belt",
		Vector3.new(6.2, 1.05, 1.05),
		Vector3.new(plot.originX + BELT_X, BELT_TOP + 0.45, z),
		COLOR_DARK,
		Enum.Material.Metal,
		model
	)
	roller.Shape = Enum.PartType.Cylinder
	roller.CanCollide = false
	markPurchased(roller, upgrade, plot.owner)
	CollectionService:AddTag(roller, Contract.Tags.Belt)
	model.PrimaryPart = roller
	model.Parent = plot.machinesFolder
	return model
end

local function buildCollectorUpgrade(plot: Plot, upgrade: Contract.UpgradeConfig, slot: Vector3): Model
	local model = Instance.new("Model")
	model.Name = upgrade.id
	local bin = createPart(
		"Collector",
		Vector3.new(3.4, 3.2, 3.4),
		Vector3.new(plot.originX + slot.X, slot.Y, slot.Z),
		PAD_COLOR.collector,
		Enum.Material.DiamondPlate,
		model
	)
	markPurchased(bin, upgrade, plot.owner)
	CollectionService:AddTag(bin, Contract.Tags.Collector)
	local glow = createPart(
		"Glow",
		Vector3.new(2.2, 0.4, 2.2),
		bin.Position + Vector3.new(0, 1.4, 0),
		COLOR_MOLTEN,
		Enum.Material.Neon,
		model
	)
	glow.CanCollide = false
	model.PrimaryPart = bin
	model.Parent = plot.machinesFolder
	return model
end

local function buildFloorUpgrade(plot: Plot, upgrade: Contract.UpgradeConfig, slot: Vector3): Model
	local model = Instance.new("Model")
	model.Name = upgrade.id
	local plate = createPart(
		"Floor",
		Vector3.new(5.5, 0.35, 5.5),
		Vector3.new(plot.originX + slot.X, slot.Y, slot.Z),
		COLOR_METAL,
		Enum.Material.DiamondPlate,
		model
	)
	markPurchased(plate, upgrade, plot.owner)
	model.PrimaryPart = plate
	model.Parent = plot.machinesFolder
	return model
end

local function buildMachine(plot: Plot, upgrade: Contract.UpgradeConfig): Model?
	local layout = plot.layout
	if upgrade.kind == "dropper" then
		local slot = layout.dropperSlot[upgrade.id]
		if slot == nil then
			return nil
		end
		return buildDropper(plot, upgrade, slot)
	elseif upgrade.kind == "upgrader" then
		for _, gate in layout.gates do
			if gate.id == upgrade.id then
				return buildUpgrader(plot, upgrade, gate.z)
			end
		end
	elseif upgrade.kind == "belt" then
		local z = layout.beltSlotZ[upgrade.id]
		if z ~= nil then
			return buildBeltUpgrade(plot, upgrade, z)
		end
	elseif upgrade.kind == "collector" then
		local slot = layout.collectorSlot[upgrade.id]
		if slot ~= nil then
			return buildCollectorUpgrade(plot, upgrade, slot)
		end
	elseif upgrade.kind == "floor" then
		local slot = layout.floorSlot[upgrade.id]
		if slot ~= nil then
			return buildFloorUpgrade(plot, upgrade, slot)
		end
	end
	return nil
end

local function hashId(id: string): number
	local hash = 0
	for index = 1, #id do
		hash += string.byte(id, index)
	end
	return hash
end

local function createIngot(plot: Plot, upgrade: Contract.UpgradeConfig)
	if #plot.drops >= MAX_DROPS then
		return
	end
	local perDrop = upgrade.cashPerDrop
	local cashValue = if perDrop ~= nil and finite(perDrop) then perDrop else 0
	local lane = plot.layout.dropperLane[upgrade.id] or 0
	local stagger = (hashId(upgrade.id) % 5) * 0.16
	local x = plot.originX + BELT_X + lane
	local z = plot.layout.beltStartZ + 1.5 + stagger
	local shade = (hashId(upgrade.id) % 3) * 14
	local part = createPart(
		"Ingot",
		Vector3.new(INGOT_SIZE, INGOT_SIZE, INGOT_SIZE),
		Vector3.new(x, INGOT_Y, z),
		Color3.fromRGB(255, 108 + shade, 42),
		Enum.Material.Neon,
		plot.dropsFolder
	)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part:SetAttribute(CASH_VALUE, cashValue)
	local drop: Drop = {
		part = part,
		x = x,
		y = INGOT_Y,
		z = z,
		cashValue = cashValue,
		born = os.clock(),
		applied = {},
	}
	table.insert(plot.drops, drop)
end

local function startDropper(plot: Plot, upgrade: Contract.UpgradeConfig)
	if plot.dropperToken[upgrade.id] ~= nil then
		return
	end
	local owner = plot.owner
	if owner == nil then
		return
	end
	local interval = upgrade.dropInterval
	if interval == nil or not finite(interval) or interval <= 0 then
		return
	end
	local waitTime = interval
	plot.tokenSerial += 1
	local token = plot.tokenSerial
	plot.dropperToken[upgrade.id] = token
	task.spawn(function()
		while plot.dropperToken[upgrade.id] == token and plot.owner == owner and owner.Parent ~= nil do
			createIngot(plot, upgrade)
			task.wait(waitTime)
		end
		if plot.dropperToken[upgrade.id] == token then
			plot.dropperToken[upgrade.id] = nil
		end
	end)
end

local function stopMissingDroppers(plot: Plot, owned: { [string]: boolean })
	local stop: { string } = {}
	for id in plot.dropperToken do
		if owned[id] ~= true then
			table.insert(stop, id)
		end
	end
	for _, id in stop do
		plot.dropperToken[id] = nil
	end
end

local function destroyMissingMachines(plot: Plot, owned: { [string]: boolean })
	local remove: { string } = {}
	for id in plot.machines do
		if owned[id] ~= true then
			table.insert(remove, id)
		end
	end
	for _, id in remove do
		local machine = plot.machines[id]
		if machine ~= nil then
			machine:Destroy()
		end
		plot.machines[id] = nil
	end
end

local function animateStripes(plot: Plot, distance: number)
	local layout = plot.layout
	local limit = layout.collectorFrontZ - 0.4
	local restart = layout.beltStartZ + 0.8
	for _, stripe in plot.stripes do
		local z = stripe.Position.Z + distance
		if z > limit then
			z = restart
		end
		stripe.Position = Vector3.new(plot.originX + BELT_X, STRIPE_Y, z)
	end
end

local function advanceDrop(plot: Plot, drop: Drop, dt: number, speed: number, owner: Player): string
	if drop.part.Parent == nil then
		return "discard"
	end
	local previousZ = drop.z
	drop.z += speed * dt
	drop.part.CFrame = CFrame.new(drop.x, drop.y, drop.z)

	local hooks = activeHooks
	for _, gate in plot.layout.gates do
		if previousZ < gate.z and drop.z >= gate.z and drop.applied[gate.id] ~= true then
			drop.applied[gate.id] = true
			if gate.z <= plot.layout.collectorFrontZ and hooks ~= nil and hooks.isOwned(owner, gate.id) then
				local value = drop.cashValue * gate.multiplier
				if finite(value) then
					drop.cashValue = value
					drop.part:SetAttribute(CASH_VALUE, value)
				end
			end
		end
	end

	local crossedCollector = previousZ < plot.layout.collectorFrontZ and drop.z >= plot.layout.collectorFrontZ
	if crossedCollector and plot.collector.Parent ~= nil then
		return "pay"
	end
	if math.abs(drop.x - (plot.originX + BELT_X)) > BELT_HALF_WIDTH + 1.5 then
		return "discard"
	end
	if drop.y < BELT_TOP - 2 or drop.z > plot.layout.collectorFrontZ + 8 or drop.z < plot.layout.beltStartZ - 12 then
		return "discard"
	end
	local travel = math.max(30, (plot.layout.collectorFrontZ - plot.layout.beltStartZ + 20) / speed * 3)
	if os.clock() - drop.born >= travel then
		return "discard"
	end
	return "keep"
end

local function stepPlot(plot: Plot, dt: number, payouts: { [Player]: number })
	local owner = plot.owner
	local speed = IDLE_BELT_SPEED
	local hooks = activeHooks
	if owner ~= nil and hooks ~= nil then
		speed = hooks.beltSpeed(owner)
	end
	if not finite(speed) or speed <= 0 then
		speed = IDLE_BELT_SPEED
	end
	animateStripes(plot, speed * dt)

	if owner == nil then
		if #plot.drops > 0 then
			clearDrops(plot)
		end
		return
	end

	local index = 1
	while index <= #plot.drops do
		local drop = plot.drops[index]
		if drop == nil then
			break
		end
		local action = advanceDrop(plot, drop, dt, speed, owner)
		if action == "keep" then
			index += 1
		else
			if action == "pay" then
				local current = payouts[owner]
				if current == nil then
					payouts[owner] = drop.cashValue
				else
					payouts[owner] = current + drop.cashValue
				end
			end
			drop.part:Destroy()
			table.remove(plot.drops, index)
		end
	end
end

local function simulation()
	while true do
		local dt = task.wait()
		if dt == dt and dt > 0 then
			if dt > 5 then
				dt = 5
			end
			local payouts: { [Player]: number } = {}
			for _, plot in plots do
				stepPlot(plot, dt, payouts)
			end
			local hooks = activeHooks
			if hooks ~= nil then
				for player, amount in payouts do
					hooks.onCollected(player, amount)
				end
			end
		end
	end
end

local function createPlot(index: number, originX: number, layout: Layout, world: Folder)
	local model = Instance.new("Model")
	model.Name = string.format("Plot%d", index)
	local floorColor = if index % 2 == 0 then COLOR_FLOOR_ALT else COLOR_FLOOR
	local floor = createPart(
		"Floor",
		Vector3.new(PLOT_WIDTH, 1, layout.depth),
		Vector3.new(originX, 0.5, 0),
		floorColor,
		Enum.Material.Concrete,
		model
	)
	model.PrimaryPart = floor

	local half = PLOT_WIDTH / 2
	local front = -layout.depth / 2
	local back = layout.depth / 2
	local wallHeight = 5
	local wallY = FLOOR_TOP + wallHeight / 2
	createPart("WallLeft", Vector3.new(1, wallHeight, layout.depth), Vector3.new(originX - half, wallY, 0), COLOR_WALL, Enum.Material.Concrete, model)
	createPart("WallRight", Vector3.new(1, wallHeight, layout.depth), Vector3.new(originX + half, wallY, 0), COLOR_WALL, Enum.Material.Concrete, model)
	createPart("WallBack", Vector3.new(PLOT_WIDTH, wallHeight, 1), Vector3.new(originX, wallY, back), COLOR_WALL, Enum.Material.Concrete, model)
	local sideWidth = half - 6
	createPart(
		"WallFrontLeft",
		Vector3.new(sideWidth, wallHeight, 1),
		Vector3.new(originX - half + sideWidth / 2, wallY, front),
		COLOR_WALL,
		Enum.Material.Concrete,
		model
	)
	createPart(
		"WallFrontRight",
		Vector3.new(sideWidth, wallHeight, 1),
		Vector3.new(originX + half - sideWidth / 2, wallY, front),
		COLOR_WALL,
		Enum.Material.Concrete,
		model
	)
	local header = createPart(
		"GateHeader",
		Vector3.new(12, 0.8, 1),
		Vector3.new(originX, FLOOR_TOP + 5.2, front),
		COLOR_RAIL,
		Enum.Material.Metal,
		model
	)
	header.CanCollide = false

	local claim = createPart(
		"Claim",
		Vector3.new(9, PAD_HEIGHT, 8),
		Vector3.new(originX, PAD_CENTER_Y, front + 8),
		COLOR_CLAIM,
		Enum.Material.DiamondPlate,
		model
	)
	claim.CanTouch = true
	CollectionService:AddTag(claim, Contract.Tags.Claim)
	local stripeA = createPart(
		"Hazard",
		Vector3.new(7.2, 0.12, 1.1),
		claim.Position + Vector3.new(0, 0.4, -1.6),
		COLOR_DARK,
		Enum.Material.SmoothPlastic,
		model
	)
	stripeA.CanCollide = false
	local stripeB = createPart(
		"Hazard",
		Vector3.new(7.2, 0.12, 1.1),
		claim.Position + Vector3.new(0, 0.4, 1.6),
		COLOR_DARK,
		Enum.Material.SmoothPlastic,
		model
	)
	stripeB.CanCollide = false

	local beltLength = math.max(layout.collectorFrontZ - layout.beltStartZ, 4)
	local beltCenterZ = (layout.beltStartZ + layout.collectorFrontZ) / 2
	local belt = createPart(
		"Belt",
		Vector3.new(BELT_HALF_WIDTH * 2, BELT_HEIGHT, beltLength),
		Vector3.new(originX + BELT_X, FLOOR_TOP + BELT_HEIGHT / 2, beltCenterZ),
		COLOR_DARK,
		Enum.Material.DiamondPlate,
		model
	)
	CollectionService:AddTag(belt, Contract.Tags.Belt)
	local railY = BELT_TOP + 0.15
	for _, side in { -1, 1 } do
		local rail = createPart(
			"Rail",
			Vector3.new(0.35, 0.4, beltLength),
			Vector3.new(originX + BELT_X + side * (BELT_HALF_WIDTH + 0.15), railY, beltCenterZ),
			COLOR_RAIL,
			Enum.Material.Metal,
			model
		)
		rail.CanCollide = false
	end

	local stripes: { BasePart } = {}
	local span = math.max(layout.collectorFrontZ - layout.beltStartZ, 4)
	local stripeCount = math.clamp(math.floor(span / 7), 3, 16)
	for stripeIndex = 1, stripeCount do
		local z = layout.beltStartZ + (stripeIndex - 0.5) * (span / stripeCount)
		local stripe = createPart(
			"Slat",
			Vector3.new(4.4, 0.1, 1.3),
			Vector3.new(originX + BELT_X, STRIPE_Y, z),
			Color3.fromRGB(70, 72, 78),
			Enum.Material.Metal,
			model
		)
		stripe.CanCollide = false
		stripe.CastShadow = false
		table.insert(stripes, stripe)
	end

	local collector = createPart(
		"Collector",
		Vector3.new(8, 5, 6),
		Vector3.new(originX + BELT_X, FLOOR_TOP + 2.5, layout.collectorCenterZ),
		Color3.fromRGB(54, 78, 70),
		Enum.Material.DiamondPlate,
		model
	)
	CollectionService:AddTag(collector, Contract.Tags.Collector)
	local crucible = createPart(
		"Crucible",
		Vector3.new(5.4, 0.8, 3.6),
		collector.Position + Vector3.new(0, 0.6, 0),
		COLOR_MOLTEN,
		Enum.Material.Neon,
		model
	)
	crucible.CanCollide = false
	local glow = Instance.new("PointLight")
	glow.Color = COLOR_MOLTEN
	glow.Range = 16
	glow.Brightness = 1.4
	glow.Parent = crucible

	local stack = createPart(
		"Stack",
		Vector3.new(3, 12, 3),
		Vector3.new(originX - half + 4, FLOOR_TOP + 6, back - 4),
		COLOR_METAL,
		Enum.Material.CorrodedMetal,
		model
	)
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(90, 90, 92)
	smoke.Opacity = 0.16
	smoke.RiseVelocity = 2.5
	smoke.Size = 1.5
	smoke.Parent = stack

	local machinesFolder = Instance.new("Folder")
	machinesFolder.Name = "Machines"
	machinesFolder.Parent = model
	local dropsFolder = Instance.new("Folder")
	dropsFolder.Name = "Drops"
	dropsFolder.Parent = model

	local pads: { [string]: BasePart } = {}
	local attributes = Contract.Attributes
	for _, upgrade in ipairs(Catalog.list()) do
		local slot = layout.padSlot[upgrade.id]
		if slot ~= nil then
			local pad = createPart(
				upgrade.id,
				Vector3.new(6, PAD_HEIGHT, 6),
				Vector3.new(originX + slot.X, slot.Y, slot.Z),
				COLOR_INACTIVE,
				Enum.Material.SmoothPlastic,
				model
			)
			pad.Transparency = 0.4
			pad.CanTouch = false
			pad:SetAttribute(attributes.UpgradeId, upgrade.id)
			pad:SetAttribute(attributes.OwnerUserId, 0)
			pad:SetAttribute(attributes.Cost, upgrade.cost)
			pad:SetAttribute(attributes.Owned, false)
			CollectionService:AddTag(pad, Contract.Tags.Pad)
			pads[upgrade.id] = pad
		end
	end

	local plot: Plot = {
		index = index,
		originX = originX,
		owner = nil,
		model = model,
		claimPad = claim,
		claimLabels = {
			addClaimLabel(claim, Enum.NormalId.Top),
			addClaimLabel(claim, Enum.NormalId.Front),
		},
		pads = pads,
		machines = {},
		machinesFolder = machinesFolder,
		dropsFolder = dropsFolder,
		drops = {},
		belt = belt,
		collector = collector,
		stripes = stripes,
		dropperToken = {},
		tokenSerial = 0,
		layout = layout,
	}
	setClaimText(plot, string.format("CLAIM\n%d", index))
	setLineOwner(plot, 0)
	CollectionService:AddTag(model, Contract.Tags.Plot)
	plots[index] = plot
	connectClaim(plot)
	for id, pad in pads do
		connectPad(plot, pad, id)
	end
	model.Parent = world
end

local function createYard(layout: Layout, world: Folder, totalWidth: number)
	local front = -layout.depth / 2
	local apron = createPart(
		"Apron",
		Vector3.new(totalWidth + 24, 0.4, 40),
		Vector3.new(0, 0.2, front - 22),
		COLOR_APRON,
		Enum.Material.Concrete,
		world
	)
	apron.Name = "Apron"

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "FoundrySpawn"
	spawn.Size = Vector3.new(16, 0.6, 16)
	spawn.CFrame = CFrame.new(0, 0.7, front - 30) * CFrame.Angles(0, math.pi, 0)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.AllowTeamChangeOnTouch = false
	spawn.Material = Enum.Material.DiamondPlate
	spawn.Color = Color3.fromRGB(72, 74, 78)
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.BottomSurface = Enum.SurfaceType.Smooth
	spawn.Parent = world

	local sign = createPart("Sign", Vector3.new(24, 6, 1), Vector3.new(0, 12, front - 16), COLOR_DARK, Enum.Material.Metal, world)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local surface = Instance.new("SurfaceGui")
		surface.Name = "SignGui"
		surface.Face = face
		surface.CanvasSize = Vector2.new(640, 180)
		surface.LightInfluence = 0
		surface.Parent = sign
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextColor3 = COLOR_RAIL
		label.Text = string.format("%s\nClaim a bay", string.upper(Contract.Theme))
		label.Parent = surface
	end
end

local function tintBaseplate()
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate ~= nil and baseplate:IsA("BasePart") then
		baseplate.Color = Color3.fromRGB(36, 37, 40)
		baseplate.Material = Enum.Material.Concrete
	end
end

function PlotWorld.build(hooks: WorldHooks)
	if built then
		return
	end
	built = true
	activeHooks = hooks
	local layout = measure(Catalog.list())
	local world = Instance.new("Folder")
	world.Name = Contract.Theme
	world.Parent = Workspace
	tintBaseplate()

	local count = Contract.PlotCount
	local stride = PLOT_WIDTH + PLOT_GAP
	local total = stride * count - PLOT_GAP
	local firstCenter = -total / 2 + PLOT_WIDTH / 2
	for index = 1, count do
		createPlot(index, firstCenter + (index - 1) * stride, layout, world)
	end
	createYard(layout, world, math.max(total, PLOT_WIDTH))
	task.spawn(simulation)
end

function PlotWorld.assign(index: number, player: Player): CFrame?
	local plot = plots[index]
	if plot == nil or plot.owner ~= nil then
		return nil
	end
	plot.owner = player
	setLineOwner(plot, player.UserId)
	setClaimText(plot, string.format("OWNED\n%d", plot.index))
	local stand = Vector3.new(plot.originX, 4, -plot.layout.depth / 2 - 10)
	local focus = Vector3.new(plot.originX, 3, 0)
	return CFrame.lookAt(stand, focus)
end

function PlotWorld.haltProduction(index: number)
	local plot = plots[index]
	if plot == nil then
		return
	end
	table.clear(plot.dropperToken)
	clearDrops(plot)
end

function PlotWorld.release(index: number)
	local plot = plots[index]
	if plot == nil then
		return
	end
	table.clear(plot.dropperToken)
	clearDrops(plot)
	plot.owner = nil
	local remove: { string } = {}
	for id in plot.machines do
		table.insert(remove, id)
	end
	for _, id in remove do
		local machine = plot.machines[id]
		if machine ~= nil then
			machine:Destroy()
		end
		plot.machines[id] = nil
	end
	local attributes = Contract.Attributes
	for _, pad in plot.pads do
		pad:SetAttribute(attributes.OwnerUserId, 0)
		pad:SetAttribute(attributes.Owned, false)
		pad.CanTouch = false
		stylePad(pad, false, false)
	end
	setLineOwner(plot, 0)
	setClaimText(plot, string.format("CLAIM\n%d", plot.index))
end

function PlotWorld.sync(index: number, owned: { [string]: boolean })
	local plot = plots[index]
	if plot == nil then
		return
	end
	stopMissingDroppers(plot, owned)
	destroyMissingMachines(plot, owned)
	local plotOwned = plot.owner ~= nil
	local userId = if plot.owner ~= nil then plot.owner.UserId else 0
	local attributes = Contract.Attributes
	for _, upgrade in ipairs(Catalog.list()) do
		local pad = plot.pads[upgrade.id]
		if pad ~= nil then
			local isOwned = owned[upgrade.id] == true
			pad:SetAttribute(attributes.OwnerUserId, userId)
			pad:SetAttribute(attributes.Owned, isOwned)
			pad.CanTouch = plotOwned
			stylePad(pad, plotOwned, isOwned)
		end
		if owned[upgrade.id] == true and plot.machines[upgrade.id] == nil then
			local machine = buildMachine(plot, upgrade)
			if machine ~= nil then
				plot.machines[upgrade.id] = machine
			end
			if upgrade.kind == "dropper" then
				startDropper(plot, upgrade)
			end
		end
	end
end

function PlotWorld.forgetPlayer(player: Player)
	for _, byPlayer in touchReady do
		byPlayer[player] = nil
	end
end

return PlotWorld
