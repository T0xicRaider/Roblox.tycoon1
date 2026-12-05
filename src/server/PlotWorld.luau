--!strict
-- Six foundry bays, built from Layout. Buttons sit beside the machine they buy.
-- Parts spawn in a dropper mouth, slide down the chute, fall onto the belt, then ride.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Contract = require(game:GetService("ReplicatedStorage").Shared.Contract)
local Layout = require(game:GetService("ReplicatedStorage").Shared.Config.Layout)
local Palette = require(game:GetService("ReplicatedStorage").Shared.Config.Palette)
local DropRecipes = require(game:GetService("ReplicatedStorage").Shared.Config.DropModels)
local Catalog = require(script.Parent:WaitForChild("Catalog"))
local Ambience = require(script.Parent:WaitForChild("Ambience"))
local DropModels = require(script.Parent:WaitForChild("DropModels"))
local Machines = require(script.Parent:WaitForChild("Machines"))
local Parts = require(script.Parent:WaitForChild("Parts"))

local IDLE_BELT_SPEED = 12
local SLIDE_SPEED = 18
local FALL_SPEED = 9
local MAX_DROPS = 300
local TOUCH_COOLDOWN = 0.5
local CASH_VALUE = "CashValue"

export type WorldHooks = {
	onClaim: (player: Player, plotIndex: number) -> (),
	onPurchase: (player: Player, upgradeId: string) -> (),
	onCollected: (player: Player, cashValue: number) -> (),
	isOwned: (player: Player, upgradeId: string) -> boolean,
	beltSpeed: (player: Player) -> number,
}

type Motion = "slide" | "fall" | "belt"

type Drop = {
	model: Model,
	part: BasePart,
	x: number,
	y: number,
	z: number,
	cashValue: number,
	born: number,
	applied: { [string]: boolean },
	motion: Motion,
	motionT: number,
	slideDuration: number,
	fallDuration: number,
	mouthX: number,
	mouthY: number,
	mouthZ: number,
	lipX: number,
	lipY: number,
	lipZ: number,
	landX: number,
	landY: number,
	landZ: number,
}

type Plot = {
	index: number,
	originX: number,
	owner: Player?,
	model: Model,
	claimPad: BasePart,
	claimLabels: { TextLabel },
	claimMotion: Machines.Motion?,
	collector: BasePart,
	collectorMotion: Machines.Motion?,
	pads: { [string]: BasePart },
	machines: { [string]: Model },
	motions: { [string]: { Machines.Motion } },
	dropMotion: { [string]: Machines.Motion },
	ambient: { Machines.Motion },
	machinesFolder: Folder,
	dropsFolder: Folder,
	dropPool: DropModels.Pool,
	drops: { Drop },
	belt: BasePart,
	stripes: { BasePart },
	dropperToken: { [string]: number },
	tokenSerial: number,
	layout: Layout.Result,
}

local plots: { Plot } = {}
local slotById: { [string]: Layout.Slot } = {}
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

local function kindOf(id: string): Contract.UpgradeKind
	local upgrade = Catalog.get(id)
	if upgrade == nil then
		return "floor"
	end
	return upgrade.kind
end

local function stylePad(pad: BasePart, plotOwned: boolean, upgradeOwned: boolean)
	if not plotOwned then
		pad.Color = Palette.inactive
		pad.Material = Enum.Material.SmoothPlastic
		pad.Transparency = 0.35
		return
	end
	pad.Transparency = 0
	if upgradeOwned then
		pad.Color = Palette.owned
		pad.Material = Enum.Material.DiamondPlate
		return
	end
	local id = pad:GetAttribute(Contract.Attributes.UpgradeId)
	local kind: Contract.UpgradeKind = "floor"
	if typeof(id) == "string" then
		kind = kindOf(id)
	end
	pad.Color = Palette.pad[kind]
	pad.Material = Enum.Material.Metal
end

local function setClaimText(plot: Plot, text: string)
	for _, label in plot.claimLabels do
		label.Text = text
	end
end

local function styleClaim(plot: Plot)
	local owned = plot.owner ~= nil
	plot.claimPad.Color = if owned then Palette.claimOwned else Palette.claim
	plot.claimPad.Material = Enum.Material.DiamondPlate
	local motion = plot.claimMotion
	if motion ~= nil then
		motion.baseBrightness = if owned then 0.35 else 1.7
		if motion.light ~= nil then
			motion.light.Color = if owned then Palette.claimOwned else Palette.claim
		end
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
		DropModels.release(plot.dropPool, drop.model)
	end
	table.clear(plot.drops)
end

local function addLabel(part: BasePart, face: Enum.NormalId, text: string, color: Color3, canvas: Vector2): TextLabel
	local surface = Instance.new("SurfaceGui")
	surface.Name = "SignGui"
	surface.Face = face
	surface.CanvasSize = canvas
	surface.LightInfluence = 0
	surface.Parent = part
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextWrapped = true
	label.TextColor3 = color
	label.Text = text
	label.Parent = surface
	return label
end

local function smoke(parent: BasePart)
	local particles = Instance.new("ParticleEmitter")
	particles.Name = "Haze"
	particles.Rate = 5
	particles.Lifetime = NumberRange.new(2.2, 3.4)
	particles.Speed = NumberRange.new(1.2, 2.2)
	particles.SpreadAngle = Vector2.new(14, 14)
	particles.Rotation = NumberRange.new(0, 360)
	particles.RotSpeed = NumberRange.new(-18, 18)
	particles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(1, 2.6),
	})
	particles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	particles.Color = ColorSequence.new(Palette.smoke, Color3.fromRGB(130, 140, 160))
	particles.LightEmission = 0.12
	particles.LightInfluence = 0.35
	particles.Parent = parent
end

local function sparks(parent: BasePart)
	local particles = Instance.new("ParticleEmitter")
	particles.Name = "Sparks"
	particles.Rate = 7
	particles.Lifetime = NumberRange.new(0.35, 0.75)
	particles.Speed = NumberRange.new(1.2, 2.6)
	particles.SpreadAngle = Vector2.new(18, 18)
	particles.EmissionDirection = Enum.NormalId.Top
	particles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	particles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	particles.Color = ColorSequence.new(Palette.molten, Palette.rail)
	particles.LightEmission = 0.75
	particles.LightInfluence = 0
	particles.Parent = parent
end

local function lamp(parent: Instance, position: Vector3)
	local pole = Parts.create({
		name = "Lamp",
		size = Vector3.new(0.55, 8, 0.55),
		position = position + Vector3.new(0, 4, 0),
		color = Palette.metal,
		material = Enum.Material.Metal,
		parent = parent,
	})
	local bulb = Parts.create({
		name = "Bulb",
		size = Vector3.new(1.3, 1.3, 1.3),
		position = pole.Position + Vector3.new(0, 4.5, 0),
		color = Palette.rail,
		material = Enum.Material.Neon,
		parent = parent,
		canCollide = false,
		shape = Enum.PartType.Ball,
		castShadow = false,
	})
	local light = Instance.new("PointLight")
	light.Color = Palette.rail
	light.Range = 22
	light.Brightness = 1.05
	light.Parent = bulb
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

local function createIngot(plot: Plot, upgrade: Contract.UpgradeConfig)
	if #plot.drops >= MAX_DROPS then
		return
	end
	local slot = slotById[upgrade.id]
	if slot == nil then
		return
	end
	local mouthXOffset = slot.mouthX
	local mouthY = slot.mouthY
	local mouthZ = slot.mouthZ
	local lipXOffset = slot.lipX
	local lipY = slot.lipY
	local lipZ = slot.lipZ
	if mouthXOffset == nil or mouthY == nil or mouthZ == nil or lipXOffset == nil or lipY == nil or lipZ == nil then
		return
	end
	local perDrop = upgrade.cashPerDrop
	local cashValue = if perDrop ~= nil and finite(perDrop) then perDrop else 0
	local layout = plot.layout
	local mouthX = plot.originX + mouthXOffset
	local lipX = plot.originX + lipXOffset
	local recipe = DropRecipes.get(upgrade.id)
	local landX = plot.originX + layout.beltX + slot.lane
	local landY = layout.floorTop + layout.beltHeight + recipe.pivotDrop + 0.15
	local landZ = lipZ
	local slideDistance = (Vector3.new(lipX, lipY, lipZ) - Vector3.new(mouthX, mouthY, mouthZ)).Magnitude
	local slideDuration = slideDistance / SLIDE_SPEED
	local fallDuration = math.max(lipY - landY, 0.4) / FALL_SPEED
	local model = DropModels.acquire(plot.dropPool, recipe, Palette.zone(slot.zone))
	local part = model.PrimaryPart
	if part == nil then
		model:Destroy()
		return
	end
	model.Parent = plot.dropsFolder
	part:SetAttribute(CASH_VALUE, cashValue)
	DropModels.pivotTo(model, Vector3.new(mouthX, mouthY, mouthZ))
	table.insert(plot.drops, {
		model = model,
		part = part,
		x = mouthX,
		y = mouthY,
		z = mouthZ,
		cashValue = cashValue,
		born = os.clock(),
		applied = {},
		motion = "slide",
		motionT = 0,
		slideDuration = slideDuration,
		fallDuration = fallDuration,
		mouthX = mouthX,
		mouthY = mouthY,
		mouthZ = mouthZ,
		lipX = lipX,
		lipY = lipY,
		lipZ = lipZ,
		landX = landX,
		landY = landY,
		landZ = landZ,
	})
	local motion = plot.dropMotion[upgrade.id]
	if motion ~= nil then
		motion.flashUntil = os.clock() + 0.18
	end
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
	plot.tokenSerial += 1
	local token = plot.tokenSerial
	plot.dropperToken[upgrade.id] = token
	local waitTime = interval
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
		if machine then
			machine:Destroy()
		end
		plot.machines[id] = nil
		plot.motions[id] = nil
		plot.dropMotion[id] = nil
	end
end

local function animateStripes(plot: Plot, distance: number)
	local layout = plot.layout
	local limit = layout.collectorFrontZ - 0.4
	local restart = layout.beltStartZ + 0.8
	local y = layout.floorTop + layout.beltHeight + 0.08
	for _, stripe in plot.stripes do
		local z = stripe.Position.Z + distance
		if z > limit then
			z = restart
		end
		stripe.Position = Vector3.new(plot.originX + layout.beltX, y, z)
	end
end

local function stepMotions(plot: Plot, now: number)
	for _, motion in plot.ambient do
		Machines.step(motion, now)
	end
	for _, group in plot.motions do
		for _, motion in group do
			Machines.step(motion, now)
		end
	end
end

local function stepOntoBelt(drop: Drop, dt: number)
	if drop.motion == "slide" then
		drop.motionT += dt
		local duration = drop.slideDuration
		local alpha = if duration <= 0 then 1 else math.clamp(drop.motionT / duration, 0, 1)
		drop.x = drop.mouthX + (drop.lipX - drop.mouthX) * alpha
		drop.y = drop.mouthY + (drop.lipY - drop.mouthY) * alpha
		drop.z = drop.mouthZ + (drop.lipZ - drop.mouthZ) * alpha
		if alpha >= 1 then
			drop.motion = "fall"
			drop.motionT = 0
			drop.x = drop.lipX
			drop.y = drop.lipY
			drop.z = drop.lipZ
		end
	elseif drop.motion == "fall" then
		drop.motionT += dt
		local duration = drop.fallDuration
		local alpha = if duration <= 0 then 1 else math.clamp(drop.motionT / duration, 0, 1)
		local eased = alpha * alpha
		drop.x = drop.lipX + (drop.landX - drop.lipX) * eased
		drop.y = drop.lipY + (drop.landY - drop.lipY) * eased
		drop.z = drop.lipZ + (drop.landZ - drop.lipZ) * eased
		if alpha >= 1 then
			drop.motion = "belt"
			drop.x = drop.landX
			drop.y = drop.landY
			drop.z = drop.landZ
		end
	end
	if drop.model.Parent ~= nil then
		DropModels.pivotTo(drop.model, Vector3.new(drop.x, drop.y, drop.z))
	end
end

local function advanceDrop(plot: Plot, drop: Drop, dt: number, speed: number, owner: Player): string
	if drop.model.Parent == nil then
		return "discard"
	end
	if drop.motion ~= "belt" then
		stepOntoBelt(drop, dt)
		return "keep"
	end
	local previousZ = drop.z
	drop.z += speed * dt
	DropModels.pivotTo(drop.model, Vector3.new(drop.x, drop.y, drop.z))

	local hooks = activeHooks
	local layout = plot.layout
	for _, gate in layout.gates do
		if previousZ < gate.z and drop.z >= gate.z and drop.applied[gate.id] ~= true then
			drop.applied[gate.id] = true
			if gate.z <= layout.collectorFrontZ and hooks ~= nil and hooks.isOwned(owner, gate.id) then
				local value = drop.cashValue * gate.multiplier
				if finite(value) then
					drop.cashValue = value
					drop.part:SetAttribute(CASH_VALUE, value)
				end
			end
		end
	end

	local crossedCollector = previousZ < layout.collectorFrontZ and drop.z >= layout.collectorFrontZ
	if crossedCollector and plot.collector.Parent ~= nil then
		return "pay"
	end
	if math.abs(drop.x - (plot.originX + layout.beltX)) > layout.beltHalfWidth + 1.5 then
		return "discard"
	end
	local beltTop = layout.floorTop + layout.beltHeight
	if drop.y < beltTop - 2 or drop.z > layout.collectorFrontZ + 8 or drop.z < layout.beltStartZ - 12 then
		return "discard"
	end
	local travel = math.max(30, (layout.collectorFrontZ - layout.beltStartZ + 20) / speed * 3)
	if os.clock() - drop.born >= travel then
		return "discard"
	end
	return "keep"
end

local function authoredSpeed(owner: Player): number
	local hooks = activeHooks
	if hooks == nil then
		return IDLE_BELT_SPEED
	end
	local authored = hooks.beltSpeed(owner)
	if not finite(authored) or authored <= 0 then
		return IDLE_BELT_SPEED
	end
	return authored
end

local function stepPlot(plot: Plot, dt: number, payouts: { [Player]: number })
	local owner = plot.owner
	local layout = plot.layout
	local speed = IDLE_BELT_SPEED
	if owner ~= nil then
		local authored = authoredSpeed(owner)
		local reference = layout.beltReferenceLength
		if reference > 0 then
			speed = authored * (layout.beltLength / reference)
		else
			speed = authored
		end
	end
	if not finite(speed) or speed <= 0 then
		speed = IDLE_BELT_SPEED
	end
	animateStripes(plot, speed * dt)
	stepMotions(plot, os.clock())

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
			DropModels.release(plot.dropPool, drop.model)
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

local function createPlot(index: number, originX: number, layout: Layout.Result, world: Folder)
	local model = Instance.new("Model")
	model.Name = string.format("Plot%d", index)
	local floorColor = if index % 2 == 0 then Palette.floorAlt else Palette.floor
	local floor = Parts.create({
		name = "Floor",
		size = Vector3.new(layout.plotWidth, 1, layout.plotDepth),
		position = Vector3.new(originX, Layout.floorCenterY(), 0),
		color = floorColor,
		material = Enum.Material.Concrete,
		parent = model,
	})
	model.PrimaryPart = floor

	local half = layout.plotWidth / 2
	local front = -layout.plotDepth / 2
	local back = layout.plotDepth / 2
	local wallHeight = 6
	local wallY = layout.floorTop + wallHeight / 2
	Parts.create({
		name = "WallLeft",
		size = Vector3.new(1, wallHeight, layout.plotDepth),
		position = Vector3.new(originX - half, wallY, 0),
		color = Palette.wall,
		material = Enum.Material.Concrete,
		parent = model,
	})
	Parts.create({
		name = "WallRight",
		size = Vector3.new(1, wallHeight, layout.plotDepth),
		position = Vector3.new(originX + half, wallY, 0),
		color = Palette.wall,
		material = Enum.Material.Concrete,
		parent = model,
	})
	Parts.create({
		name = "WallBack",
		size = Vector3.new(layout.plotWidth, wallHeight, 1),
		position = Vector3.new(originX, wallY, back),
		color = Palette.wall,
		material = Enum.Material.Concrete,
		parent = model,
	})
	local sideWidth = half - 8
	Parts.create({
		name = "WallFrontLeft",
		size = Vector3.new(sideWidth, wallHeight, 1),
		position = Vector3.new(originX - half + sideWidth / 2, wallY, front),
		color = Palette.wall,
		material = Enum.Material.Concrete,
		parent = model,
	})
	Parts.create({
		name = "WallFrontRight",
		size = Vector3.new(sideWidth, wallHeight, 1),
		position = Vector3.new(originX + half - sideWidth / 2, wallY, front),
		color = Palette.wall,
		material = Enum.Material.Concrete,
		parent = model,
	})
	local header = Parts.create({
		name = "GateHeader",
		size = Vector3.new(16, 0.8, 1),
		position = Vector3.new(originX, layout.floorTop + 6.4, front),
		color = Palette.rail,
		material = Enum.Material.Metal,
		parent = model,
		canCollide = false,
	})
	local bayName = string.format("BAY %d", index)
	addLabel(header, Enum.NormalId.Front, bayName, Palette.sign, Vector2.new(480, 80))
	addLabel(header, Enum.NormalId.Back, bayName, Palette.sign, Vector2.new(480, 80))

	for _, zone in layout.zones do
		local length = math.max(2, zone.z1 - zone.z0)
		local z = (zone.z0 + zone.z1) / 2
		local color = Palette.zone(zone.index)
		for _, side in { -1, 1 } do
			local x = originX + side * 38
			Parts.create({
				name = "Runner",
				size = Vector3.new(7, 0.08, length),
				position = Vector3.new(x, layout.floorTop + 0.05, z),
				color = color,
				material = Enum.Material.SmoothPlastic,
				parent = model,
				canCollide = false,
				canTouch = false,
				castShadow = false,
			})
			Parts.create({
				name = "Inlay",
				size = Vector3.new(1.05, 0.08, length),
				position = Vector3.new(x, layout.floorTop + 0.09, z),
				color = color,
				material = Enum.Material.Neon,
				parent = model,
				canCollide = false,
				canTouch = false,
				castShadow = false,
				transparency = 0.15,
			})
		end
	end

	local claim = Parts.create({
		name = "Claim",
		size = Vector3.new(layout.claimSizeX, layout.padHeight, layout.claimSizeZ),
		position = Vector3.new(originX + layout.claimX, layout.claimCenterY, layout.claimZ),
		color = Palette.claim,
		material = Enum.Material.DiamondPlate,
		parent = model,
		canTouch = true,
	})
	CollectionService:AddTag(claim, Contract.Tags.Claim)
	for _, offset in { -1.6, 1.6 } do
		Parts.create({
			name = "Hazard",
			size = Vector3.new(7.4, 0.1, 0.9),
			position = claim.Position + Vector3.new(0, 0.4, offset),
			color = Palette.dark,
			material = Enum.Material.SmoothPlastic,
			parent = model,
			canCollide = false,
			canTouch = false,
		})
	end
	local claimLight = Instance.new("PointLight")
	claimLight.Color = Palette.claim
	claimLight.Range = 16
	claimLight.Brightness = 1.7
	claimLight.Parent = claim
	local claimMotion: Machines.Motion = {
		kind = "pulse",
		part = nil,
		light = claimLight,
		position = nil,
		base = nil,
		rate = 2,
		amplitude = 0,
		baseBrightness = 1.7,
		flashUntil = nil,
	}

	for _, point in layout.guide do
		Parts.create({
			name = "Guide",
			size = Vector3.new(2.4, 0.08, 2.4),
			position = Vector3.new(originX + point.x, layout.floorTop + 0.08, point.z),
			color = Palette.rail,
			material = Enum.Material.Neon,
			parent = model,
			canCollide = false,
			canTouch = false,
			castShadow = false,
			transparency = 0.2,
		})
	end

	local beltLength = math.max(layout.collectorFrontZ - layout.beltStartZ, 4)
	local beltCenterZ = (layout.beltStartZ + layout.collectorFrontZ) / 2
	local belt = Parts.create({
		name = "Belt",
		size = Vector3.new(layout.beltHalfWidth * 2, layout.beltHeight, beltLength),
		position = Vector3.new(originX + layout.beltX, layout.floorTop + layout.beltHeight / 2, beltCenterZ),
		color = Palette.belt,
		material = Enum.Material.DiamondPlate,
		parent = model,
	})
	CollectionService:AddTag(belt, Contract.Tags.Belt)
	local railY = layout.floorTop + layout.beltHeight + 0.2
	for _, side in { -1, 1 } do
		local rail = Parts.create({
			name = "Rail",
			size = Vector3.new(0.35, 0.45, beltLength),
			position = Vector3.new(originX + layout.beltX + side * (layout.beltHalfWidth + 0.2), railY, beltCenterZ),
			color = Palette.rail,
			material = Enum.Material.Metal,
			parent = model,
			canCollide = false,
		})
		rail.CanCollide = false
	end

	local stripes: { BasePart } = {}
	local span = math.max(layout.collectorFrontZ - layout.beltStartZ, 4)
	local stripeCount = math.clamp(math.floor(span / 7), 4, 28)
	local stripeY = layout.floorTop + layout.beltHeight + 0.08
	for stripeIndex = 1, stripeCount do
		local z = layout.beltStartZ + (stripeIndex - 0.5) * (span / stripeCount)
		local stripe = Parts.create({
			name = "Slat",
			size = Vector3.new(layout.beltHalfWidth * 2 - 1.2, 0.08, 1.15),
			position = Vector3.new(originX + layout.beltX, stripeY, z),
			color = if stripeIndex % 2 == 0 then Palette.slat else Palette.rail,
			material = Enum.Material.Neon,
			parent = model,
			canCollide = false,
			canTouch = false,
			castShadow = false,
		})
		table.insert(stripes, stripe)
	end

	local collector = Parts.create({
		name = "Collector",
		size = Vector3.new(9, 5.4, 7),
		position = Vector3.new(originX + layout.beltX, layout.floorTop + 2.7, layout.collectorCenterZ),
		color = Palette.collector,
		material = Enum.Material.DiamondPlate,
		parent = model,
	})
	CollectionService:AddTag(collector, Contract.Tags.Collector)
	local crucible = Parts.create({
		name = "Crucible",
		size = Vector3.new(6.2, 0.7, 4.2),
		position = collector.Position + Vector3.new(0, 0.8, 0),
		color = Palette.molten,
		material = Enum.Material.Neon,
		parent = model,
		canCollide = false,
	})
	sparks(crucible)
	local collectorLight = Instance.new("PointLight")
	collectorLight.Color = Palette.molten
	collectorLight.Range = 20
	collectorLight.Brightness = 1.3
	collectorLight.Parent = crucible
	local collectorMotion: Machines.Motion = {
		kind = "pulse",
		part = nil,
		light = collectorLight,
		position = nil,
		base = nil,
		rate = 1.8,
		amplitude = 0,
		baseBrightness = 1.3,
		flashUntil = nil,
	}
	Parts.create({
		name = "PayApron",
		size = Vector3.new(52, 0.08, 18),
		position = Vector3.new(originX + 12, layout.floorTop + 0.08, layout.collectorCenterZ),
		color = Palette.collector,
		material = Enum.Material.SmoothPlastic,
		parent = model,
		canCollide = false,
		canTouch = false,
		castShadow = false,
		transparency = 0.12,
	})

	local stack = Parts.create({
		name = "Stack",
		size = Vector3.new(3.2, 14, 3.2),
		position = Vector3.new(originX - half + 5, layout.floorTop + 7, back - 5),
		color = Palette.metal,
		material = Enum.Material.CorrodedMetal,
		parent = model,
	})
	smoke(stack)

	local machinesFolder = Instance.new("Folder")
	machinesFolder.Name = "Machines"
	machinesFolder.Parent = model
	local dropsFolder = Instance.new("Folder")
	dropsFolder.Name = "Drops"
	dropsFolder.Parent = model

	local pads: { [string]: BasePart } = {}
	local attributes = Contract.Attributes
	for _, slot in layout.slots do
		local upgrade = Catalog.get(slot.id)
		if upgrade ~= nil then
			local pad = Parts.create({
				name = slot.id,
				size = Vector3.new(layout.padSize, layout.padHeight, layout.padSize),
				position = Vector3.new(originX + slot.padX, slot.padY, slot.padZ),
				color = Palette.inactive,
				material = Enum.Material.SmoothPlastic,
				parent = model,
				canTouch = false,
				transparency = 0.35,
			})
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
			addLabel(claim, Enum.NormalId.Top, "", Color3.fromRGB(28, 20, 12), Vector2.new(280, 220)),
			addLabel(claim, Enum.NormalId.Front, "", Color3.fromRGB(28, 20, 12), Vector2.new(280, 220)),
		},
		claimMotion = claimMotion,
		collector = collector,
		collectorMotion = collectorMotion,
		pads = pads,
		machines = {},
		motions = {},
		dropMotion = {},
		ambient = { claimMotion, collectorMotion },
		machinesFolder = machinesFolder,
		dropsFolder = dropsFolder,
		dropPool = DropModels.pool(),
		drops = {},
		belt = belt,
		stripes = stripes,
		dropperToken = {},
		tokenSerial = 0,
		layout = layout,
	}
	setClaimText(plot, string.format("CLAIM\n%d", index))
	model.Destroying:Connect(function()
		DropModels.destroyPool(plot.dropPool)
	end)
	setLineOwner(plot, 0)
	styleClaim(plot)
	CollectionService:AddTag(model, Contract.Tags.Plot)
	plots[index] = plot
	connectClaim(plot)
	for id, pad in pads do
		connectPad(plot, pad, id)
	end
	model.Parent = world
end

local function createYard(layout: Layout.Result, world: Folder, origins: { number })
	local front = -layout.plotDepth / 2
	local count = #origins
	local stride = layout.plotWidth + layout.plotGap
	local total = if count > 0 then stride * count - layout.plotGap else layout.plotWidth
	local stripLength = Layout.approachLength
	for _, originX in origins do
		Parts.create({
			name = "Approach",
			size = Vector3.new(16, 1, stripLength),
			position = Vector3.new(originX, Layout.floorCenterY(), front - stripLength / 2),
			color = Palette.path,
			material = Enum.Material.Concrete,
			parent = world,
		})
		lamp(world, Vector3.new(originX - 14, 0, front - 8))
		lamp(world, Vector3.new(originX + 14, 0, front - 8))
	end

	local plazaDepth = 72
	local plaza = Parts.create({
		name = "Plaza",
		size = Vector3.new(total + 80, 1, plazaDepth),
		position = Vector3.new(0, Layout.floorCenterY(), front - Layout.approachLength - plazaDepth / 2),
		color = Palette.plaza,
		material = Enum.Material.Concrete,
		parent = world,
	})
	local plazaZ = plaza.Position.Z
	for _, point in ipairs(Layout.spawnPoints(count, layout)) do
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "FoundrySpawn"
		spawn.Size = Vector3.new(12, Layout.spawnThickness, 12)
		spawn.CFrame = CFrame.new(point.x, point.y, point.z) * CFrame.Angles(0, math.pi, 0)
		spawn.Anchored = true
		spawn.Neutral = true
		spawn.Duration = 0
		spawn.AllowTeamChangeOnTouch = false
		spawn.Material = Enum.Material.DiamondPlate
		spawn.Color = Palette.metal
		spawn.TopSurface = Enum.SurfaceType.Smooth
		spawn.BottomSurface = Enum.SurfaceType.Smooth
		spawn.Parent = world
	end

	local sign = Parts.create({
		name = "Sign",
		size = Vector3.new(28, 7, 1),
		position = Vector3.new(0, 9, plazaZ - plazaDepth / 2 + 8),
		color = Palette.dark,
		material = Enum.Material.Metal,
		parent = world,
		canCollide = false,
	})
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local surface = Instance.new("SurfaceGui")
		surface.Name = "SignGui"
		surface.Face = face
		surface.CanvasSize = Vector2.new(700, 200)
		surface.LightInfluence = 0
		surface.Parent = sign
		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Size = UDim2.fromScale(1, 0.62)
		title.Font = Enum.Font.GothamBold
		title.TextScaled = true
		title.TextColor3 = Palette.sign
		title.Text = string.upper(Contract.Theme)
		title.Parent = surface
		local subtitle = Instance.new("TextLabel")
		subtitle.BackgroundTransparency = 1
		subtitle.Position = UDim2.fromScale(0, 0.58)
		subtitle.Size = UDim2.fromScale(1, 0.36)
		subtitle.Font = Enum.Font.Gotham
		subtitle.TextScaled = true
		subtitle.TextColor3 = Palette.rail
		subtitle.Text = "Claim a gold bay"
		subtitle.Parent = surface
	end

	local lampZ = plazaZ + plazaDepth / 2 - 8
	local edge = total / 2 + 10
	local x = -edge
	while x <= edge do
		lamp(world, Vector3.new(x, 0, lampZ))
		x += 140
	end
end

function PlotWorld.build(hooks: WorldHooks)
	if built then
		return
	end
	built = true
	activeHooks = hooks
	local layout = Layout.compute(Catalog.list())
	table.clear(slotById)
	for _, slot in layout.slots do
		slotById[slot.id] = slot
	end

	local world = Instance.new("Folder")
	world.Name = Contract.Theme
	world.Parent = Workspace

	local count = Contract.PlotCount
	local origins = Layout.plotOrigins(count, layout)
	for index, originX in ipairs(origins) do
		createPlot(index, originX, layout, world)
	end
	createYard(layout, world, origins)
	task.spawn(simulation)

	-- Lighting is cosmetic. A failed write must not skip the bays already built above.
	local baseplateSize = Layout.baseplateSize(count, layout)
	local applied, err = pcall(function()
		Ambience.apply(baseplateSize)
	end)
	if not applied then
		warn("[Foundry] Lighting could not be applied. The bays are still built. " .. tostring(err))
	end
end

function PlotWorld.assign(index: number, player: Player): CFrame?
	local plot = plots[index]
	if plot == nil or plot.owner ~= nil then
		return nil
	end
	plot.owner = player
	setLineOwner(plot, player.UserId)
	setClaimText(plot, string.format("OWNED\n%d", plot.index))
	styleClaim(plot)
	local layout = plot.layout
	local stand = Vector3.new(plot.originX + layout.arrivalX, 4, layout.arrivalZ)
	local focus = Vector3.new(plot.originX + layout.lookX, 3, layout.lookZ)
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
		if machine then
			machine:Destroy()
		end
		plot.machines[id] = nil
	end
	table.clear(plot.motions)
	table.clear(plot.dropMotion)
	local attributes = Contract.Attributes
	for _, pad in plot.pads do
		pad:SetAttribute(attributes.OwnerUserId, 0)
		pad:SetAttribute(attributes.Owned, false)
		pad.CanTouch = false
		stylePad(pad, false, false)
	end
	if plot.collectorMotion ~= nil then
		plot.collectorMotion.baseBrightness = 1.3
	end
	plot.collector.Color = Palette.collector
	setLineOwner(plot, 0)
	setClaimText(plot, string.format("CLAIM\n%d", plot.index))
	styleClaim(plot)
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
	local ownsCollector = false
	for _, upgrade in ipairs(Catalog.list()) do
		local pad = plot.pads[upgrade.id]
		if pad then
			local isOwned = owned[upgrade.id] == true
			pad:SetAttribute(attributes.OwnerUserId, userId)
			pad:SetAttribute(attributes.Owned, isOwned)
			pad.CanTouch = plotOwned
			stylePad(pad, plotOwned, isOwned)
		end
		if owned[upgrade.id] == true and upgrade.kind == "collector" then
			ownsCollector = true
		end
		if owned[upgrade.id] == true and not plot.machines[upgrade.id] then
			local slot = slotById[upgrade.id]
			if slot ~= nil then
				local builtMachine = Machines.build(plot.originX, slot, upgrade, plot.owner, plot.machinesFolder)
				if builtMachine ~= nil then
					plot.machines[upgrade.id] = builtMachine.model
					plot.motions[upgrade.id] = builtMachine.motions
					if upgrade.kind == "dropper" then
						for _, motion in builtMachine.motions do
							if motion.kind == "pulse" and motion.light ~= nil and motion.light.Parent ~= nil then
								local mouth = motion.light.Parent
								if mouth:IsA("BasePart") and mouth.Name == "Mouth" then
									plot.dropMotion[upgrade.id] = motion
								end
							end
						end
						startDropper(plot, upgrade)
					end
				end
			end
		end
	end
	plot.collector.Color = if ownsCollector then Color3.fromRGB(78, 214, 164) else Palette.collector
	if plot.collectorMotion ~= nil then
		plot.collectorMotion.baseBrightness = if ownsCollector then 2.1 else 1.3
	end
end

function PlotWorld.celebrate(index: number, upgradeId: string)
	local plot = plots[index]
	if plot == nil then
		return
	end
	local pad = plot.pads[upgradeId]
	if not pad then
		return
	end
	local slot = slotById[upgradeId]
	local color = if slot ~= nil then Palette.zone(slot.zone) else Palette.rail
	task.spawn(function()
		local bits: { { part: Part, velocity: Vector3 } } = {}
		local origin = pad.Position + Vector3.new(0, 1.3, 0)
		for bitIndex = 1, 7 do
			local angle = (bitIndex / 7) * math.pi * 2
			local part = Parts.create({
				name = "Spark",
				size = Vector3.new(0.45, 0.45, 0.45),
				position = origin,
				color = color,
				material = Enum.Material.Neon,
				parent = plot.dropsFolder,
				canCollide = false,
				canTouch = false,
				canQuery = false,
				castShadow = false,
			})
			table.insert(bits, {
				part = part,
				velocity = Vector3.new(math.cos(angle) * 8, 10, math.sin(angle) * 8),
			})
		end
		local elapsed = 0
		while elapsed < 0.55 do
			local dt = task.wait()
			if dt ~= dt or dt <= 0 then
				continue
			end
			if dt > 0.1 then
				dt = 0.1
			end
			elapsed += dt
			for _, bit in bits do
				if bit.part.Parent ~= nil then
					bit.velocity += Vector3.new(0, -28 * dt, 0)
					bit.part.Position += bit.velocity * dt
					bit.part.Transparency = math.clamp(elapsed / 0.55, 0, 1)
				end
			end
		end
		for _, bit in bits do
			bit.part:Destroy()
		end
	end)
end

function PlotWorld.forgetPlayer(player: Player)
	for _, byPlayer in touchReady do
		byPlayer[player] = nil
	end
end

return PlotWorld
