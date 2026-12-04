--!strict
-- Purchased machines. The button is placed by Layout; the model is built beside it.
-- Upgraders and belts also have a piece on the belt, which is what the simulation uses.

local CollectionService = game:GetService("CollectionService")

local Contract = require(game:GetService("ReplicatedStorage").Shared.Contract)
local Layout = require(game:GetService("ReplicatedStorage").Shared.Config.Layout)
local Palette = require(game:GetService("ReplicatedStorage").Shared.Config.Palette)
local Parts = require(script.Parent:WaitForChild("Parts"))

export type Motion = {
	kind: "spin" | "bob" | "pulse",
	part: BasePart?,
	light: PointLight?,
	position: Vector3?,
	base: CFrame?,
	rate: number,
	amplitude: number,
	baseBrightness: number,
	flashUntil: number?,
}

export type Built = {
	model: Model,
	motions: { Motion },
}

local Machines = {}

local function world(originX: number, x: number, y: number, z: number): Vector3
	return Vector3.new(originX + x, y, z)
end

local function mark(part: BasePart, upgrade: Contract.UpgradeConfig, owner: Player?)
	local attributes = Contract.Attributes
	part:SetAttribute(attributes.UpgradeId, upgrade.id)
	part:SetAttribute(attributes.OwnerUserId, if owner ~= nil then owner.UserId else 0)
	part:SetAttribute(attributes.Cost, upgrade.cost)
	part:SetAttribute(attributes.Owned, true)
end

local function spin(part: BasePart, rate: number): Motion
	return {
		kind = "spin",
		part = part,
		light = nil,
		position = part.Position,
		base = nil,
		rate = rate,
		amplitude = 0,
		baseBrightness = 0,
		flashUntil = nil,
	}
end

local function bob(part: BasePart, rate: number, amplitude: number): Motion
	return {
		kind = "bob",
		part = part,
		light = nil,
		position = nil,
		base = part.CFrame,
		rate = rate,
		amplitude = amplitude,
		baseBrightness = 0,
		flashUntil = nil,
	}
end

local function pulse(light: PointLight, rate: number, brightness: number): Motion
	return {
		kind = "pulse",
		part = nil,
		light = light,
		position = nil,
		base = nil,
		rate = rate,
		amplitude = 0,
		baseBrightness = brightness,
		flashUntil = nil,
	}
end

local function lightOn(parent: BasePart, color: Color3, range: number, brightness: number): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Parent = parent
	return light
end

function Machines.step(motion: Motion, now: number)
	if motion.kind == "spin" and motion.part ~= nil and motion.part.Parent ~= nil and motion.position ~= nil then
		motion.part.CFrame = CFrame.new(motion.position) * CFrame.Angles(0, now * motion.rate, 0)
		return
	end
	if motion.kind == "bob" and motion.part ~= nil and motion.part.Parent ~= nil and motion.base ~= nil then
		local offset = math.sin(now * motion.rate) * motion.amplitude
		motion.part.CFrame = motion.base * CFrame.new(0, offset, 0)
		return
	end
	if motion.kind == "pulse" and motion.light ~= nil and motion.light.Parent ~= nil then
		local flashing = motion.flashUntil ~= nil and now < motion.flashUntil
		local wave = 0.72 + 0.28 * math.sin(now * motion.rate)
		local scale = if flashing then 2.4 else wave
		motion.light.Brightness = motion.baseBrightness * scale
	end
end

local function buildDropper(
	originX: number,
	slot: Layout.Slot,
	upgrade: Contract.UpgradeConfig,
	owner: Player?,
	parent: Instance,
	accent: Color3
): Built
	local model = Instance.new("Model")
	model.Name = upgrade.id
	local base = Parts.create({
		name = "Dropper",
		size = Vector3.new(3.3, 2.2, 3.3),
		position = world(originX, slot.machineX, slot.machineY, slot.machineZ),
		color = accent,
		material = Enum.Material.CorrodedMetal,
		parent = model,
	})
	mark(base, upgrade, owner)
	CollectionService:AddTag(base, Contract.Tags.Dropper)
	Parts.create({
		name = "Furnace",
		size = Vector3.new(2.3, 2.2, 2.3),
		position = base.Position + Vector3.new(0, 2, 0),
		color = Palette.dark,
		material = Enum.Material.Metal,
		parent = model,
	})
	local mouthX = if slot.mouthX ~= nil then slot.mouthX else slot.machineX
	local mouthY = if slot.mouthY ~= nil then slot.mouthY else slot.machineY + 3.15
	local mouthZ = if slot.mouthZ ~= nil then slot.mouthZ else slot.machineZ
	local lipX = if slot.lipX ~= nil then slot.lipX else Layout.beltX
	local lipY = if slot.lipY ~= nil then slot.lipY else mouthY - 1.7
	local lipZ = if slot.lipZ ~= nil then slot.lipZ else slot.machineZ
	local mouthPos = world(originX, mouthX, mouthY, mouthZ)
	local lipPos = world(originX, lipX, lipY, lipZ)
	local bodyTop = base.Position.Y + 3.15
	if mouthPos.Y > bodyTop + 0.3 then
		local neckHeight = mouthPos.Y - bodyTop
		Parts.create({
			name = "Neck",
			size = Vector3.new(1.05, neckHeight, 1.05),
			position = Vector3.new(mouthPos.X - 0.25, (bodyTop + mouthPos.Y) / 2, mouthPos.Z),
			color = Palette.dark,
			material = Enum.Material.Metal,
			parent = model,
		})
	end
	Parts.create({
		name = "Hopper",
		size = Vector3.new(1.25, 1.05, 1.25),
		position = mouthPos + Vector3.new(-0.2, 0.1, 0),
		color = Palette.dark,
		material = Enum.Material.Metal,
		parent = model,
	})
	local mouth = Parts.create({
		name = "Mouth",
		size = Vector3.new(0.85, 0.32, 0.85),
		position = mouthPos,
		color = Palette.molten,
		material = Enum.Material.Neon,
		parent = model,
		canCollide = false,
	})
	local delta = lipPos - mouthPos
	local length = delta.Magnitude
	if length < 0.2 then
		length = 0.2
	end
	local direction = if delta.Magnitude > 0.05 then delta.Unit else Vector3.xAxis
	local side = direction:Cross(Vector3.yAxis)
	if side.Magnitude < 0.05 then
		side = direction:Cross(Vector3.zAxis)
	end
	side = side.Unit
	local up = side:Cross(direction).Unit
	local chute = Parts.create({
		name = "Chute",
		size = Vector3.new(length, 0.22, 1.2),
		position = mouthPos + delta * 0.5,
		color = Palette.metal,
		material = Enum.Material.Metal,
		parent = model,
		canCollide = false,
	})
	chute.CFrame = CFrame.fromMatrix(mouthPos + delta * 0.5 - up * 0.62, direction, up)
	local piston = Parts.create({
		name = "Piston",
		size = Vector3.new(0.7, 0.7, 0.7),
		position = mouth.Position + Vector3.new(0, 0.7, 0),
		color = accent,
		material = Enum.Material.Metal,
		parent = model,
		canCollide = false,
	})
	local gear = Parts.create({
		name = "Gear",
		size = Vector3.new(1.3, 0.28, 1.3),
		position = base.Position + Vector3.new(0, 2.55, 0),
		color = Palette.rail,
		material = Enum.Material.Metal,
		parent = model,
		canCollide = false,
		castShadow = false,
	})
	local glow = lightOn(mouth, Palette.molten, 12, 1.15)
	model.PrimaryPart = base
	model.Parent = parent
	return {
		model = model,
		motions = {
			bob(piston, 3.2, 0.16),
			spin(gear, 1.6),
			pulse(glow, 2.4, 1.15),
		},
	}
end

local function buildUpgrader(
	originX: number,
	slot: Layout.Slot,
	upgrade: Contract.UpgradeConfig,
	owner: Player?,
	parent: Instance,
	accent: Color3
): Built
	local model = Instance.new("Model")
	model.Name = upgrade.id
	local beltX = originX + Layout.beltX
	local z = if slot.gateZ ~= nil then slot.gateZ else slot.machineZ
	Parts.create({
		name = "Post",
		size = Vector3.new(0.7, 4.2, 0.7),
		position = Vector3.new(beltX - 4.2, Layout.floorTop + 2.1, z),
		color = Palette.metal,
		material = Enum.Material.Metal,
		parent = model,
	})
	Parts.create({
		name = "Post",
		size = Vector3.new(0.7, 4.2, 0.7),
		position = Vector3.new(beltX + 4.2, Layout.floorTop + 2.1, z),
		color = Palette.metal,
		material = Enum.Material.Metal,
		parent = model,
	})
	local beam = Parts.create({
		name = "Upgrader",
		size = Vector3.new(9.2, 0.55, 0.9),
		position = Vector3.new(beltX, Layout.floorTop + 4.3, z),
		color = accent,
		material = Enum.Material.Metal,
		parent = model,
		canCollide = false,
	})
	mark(beam, upgrade, owner)
	local coil = Parts.create({
		name = "Coil",
		size = Vector3.new(3.2, 0.32, 0.32),
		position = Vector3.new(beltX, Layout.floorTop + 3.55, z),
		color = accent,
		material = Enum.Material.Neon,
		parent = model,
		canCollide = false,
		castShadow = false,
	})
	local console = Parts.create({
		name = "Console",
		size = Vector3.new(3.2, 2.4, 2.4),
		position = world(originX, slot.machineX, Layout.floorTop + 1.2, slot.machineZ),
		color = Palette.dark,
		material = Enum.Material.Metal,
		parent = model,
	})
	local screen = Parts.create({
		name = "Screen",
		size = Vector3.new(1.8, 1.1, 0.2),
		position = console.Position + Vector3.new(-slot.side * 1.5, 0.7, 0),
		color = accent,
		material = Enum.Material.Neon,
		parent = model,
		canCollide = false,
	})
	local glow = lightOn(coil, accent, 10, 0.9)
	model.PrimaryPart = beam
	model.Parent = parent
	return {
		model = model,
		motions = {
			spin(coil, 2.1),
			pulse(glow, 2, 0.9),
			pulse(lightOn(screen, accent, 8, 0.7), 1.5, 0.7),
		},
	}
end

local function buildBelt(
	originX: number,
	slot: Layout.Slot,
	upgrade: Contract.UpgradeConfig,
	owner: Player?,
	parent: Instance,
	accent: Color3
): Built
	local model = Instance.new("Model")
	model.Name = upgrade.id
	-- The roller marks the belt section this button buys. The motor sits beside the pad.
	local roller = Parts.create({
		name = "Belt",
		size = Vector3.new(7.4, 1.15, 1.15),
		position = Vector3.new(originX + Layout.beltX, Layout.floorTop + Layout.beltHeight + 0.5, slot.padZ),
		color = Palette.dark,
		material = Enum.Material.Metal,
		parent = model,
		canCollide = false,
		shape = Enum.PartType.Cylinder,
	})
	mark(roller, upgrade, owner)
	CollectionService:AddTag(roller, Contract.Tags.Belt)
	local motor = Parts.create({
		name = "Motor",
		size = Vector3.new(2.6, 2.2, 2.6),
		position = world(originX, slot.machineX, Layout.floorTop + 1.1, slot.machineZ),
		color = Palette.dark,
		material = Enum.Material.Metal,
		parent = model,
	})
	local hub = Parts.create({
		name = "Hub",
		size = Vector3.new(1.5, 0.35, 1.5),
		position = motor.Position + Vector3.new(0, 1.3, 0),
		color = accent,
		material = Enum.Material.Neon,
		parent = model,
		canCollide = false,
		castShadow = false,
	})
	model.PrimaryPart = roller
	model.Parent = parent
	return {
		model = model,
		motions = { spin(hub, 2.4) },
	}
end

local function buildFloor(
	originX: number,
	slot: Layout.Slot,
	upgrade: Contract.UpgradeConfig,
	owner: Player?,
	parent: Instance,
	accent: Color3
): Built
	local model = Instance.new("Model")
	model.Name = upgrade.id
	local center = world(originX, slot.machineX, Layout.floorTop + 2.3, slot.machineZ)
	Parts.create({
		name = "Post",
		size = Vector3.new(0.7, 4.6, 0.7),
		position = center + Vector3.new(0, 0, -2.2),
		color = Palette.metal,
		material = Enum.Material.Metal,
		parent = model,
	})
	Parts.create({
		name = "Post",
		size = Vector3.new(0.7, 4.6, 0.7),
		position = center + Vector3.new(0, 0, 2.2),
		color = Palette.metal,
		material = Enum.Material.Metal,
		parent = model,
	})
	local beam = Parts.create({
		name = "Floor",
		size = Vector3.new(0.8, 0.55, 5.2),
		position = center + Vector3.new(0, 2.2, 0),
		color = accent,
		material = Enum.Material.Metal,
		parent = model,
		canCollide = false,
	})
	mark(beam, upgrade, owner)
	local strip = Parts.create({
		name = "Strip",
		size = Vector3.new(0.25, 0.25, 4.4),
		position = beam.Position + Vector3.new(-slot.side * 0.2, -0.15, 0),
		color = accent,
		material = Enum.Material.Neon,
		parent = model,
		canCollide = false,
		castShadow = false,
	})
	model.PrimaryPart = beam
	model.Parent = parent
	return {
		model = model,
		motions = { pulse(lightOn(strip, accent, 9, 0.8), 1.4, 0.8) },
	}
end

local function buildCollector(
	originX: number,
	slot: Layout.Slot,
	upgrade: Contract.UpgradeConfig,
	owner: Player?,
	parent: Instance,
	accent: Color3
): Built
	local model = Instance.new("Model")
	model.Name = upgrade.id
	local bin = Parts.create({
		name = "Collector",
		size = Vector3.new(3.6, 3.2, 3.6),
		position = world(originX, slot.machineX, slot.machineY, slot.machineZ),
		color = Palette.collector,
		material = Enum.Material.DiamondPlate,
		parent = model,
	})
	mark(bin, upgrade, owner)
	CollectionService:AddTag(bin, Contract.Tags.Collector)
	local glow = Parts.create({
		name = "Glow",
		size = Vector3.new(2.2, 0.35, 2.2),
		position = bin.Position + Vector3.new(0, 1.5, 0),
		color = accent,
		material = Enum.Material.Neon,
		parent = model,
		canCollide = false,
	})
	model.PrimaryPart = bin
	model.Parent = parent
	return {
		model = model,
		motions = { pulse(lightOn(glow, Palette.molten, 12, 1.2), 2.2, 1.2) },
	}
end

function Machines.build(
	originX: number,
	slot: Layout.Slot,
	upgrade: Contract.UpgradeConfig,
	owner: Player?,
	parent: Instance
): Built?
	local accent = Palette.zone(slot.zone)
	if slot.kind == "dropper" then
		return buildDropper(originX, slot, upgrade, owner, parent, accent)
	elseif slot.kind == "upgrader" then
		return buildUpgrader(originX, slot, upgrade, owner, parent, accent)
	elseif slot.kind == "belt" then
		return buildBelt(originX, slot, upgrade, owner, parent, accent)
	elseif slot.kind == "floor" then
		return buildFloor(originX, slot, upgrade, owner, parent, accent)
	elseif slot.kind == "collector" then
		return buildCollector(originX, slot, upgrade, owner, parent, accent)
	end
	return nil
end

return Machines
