--!strict
-- Builds and reuses the drop models described in docs/DROP_VISUALS.md.
-- Motion stays in PlotWorld. This module only assembles anchored primitives.

local Recipes = require(game:GetService("ReplicatedStorage").Shared.Config.DropModels)

local IDLE_CAP = 2
local DARK = Color3.fromRGB(16, 18, 32)

local MATERIALS: { [Recipes.Material]: Enum.Material } = {
	SmoothPlastic = Enum.Material.SmoothPlastic,
	Metal = Enum.Material.Metal,
	DiamondPlate = Enum.Material.DiamondPlate,
	CorrodedMetal = Enum.Material.CorrodedMetal,
	Neon = Enum.Material.Neon,
}

local DropModels = {}

export type Pool = {
	idle: { [string]: { Model } },
}

local function colorOf(item: Recipes.Piece, zoneColor: Color3): Color3
	local spec = item.color
	local body: Color3
	if typeof(spec) == "table" then
		local red = spec[1]
		local green = spec[2]
		local blue = spec[3]
		if red == nil or green == nil or blue == nil then
			body = zoneColor
		else
			body = Color3.fromRGB(red, green, blue)
		end
	elseif spec == "dark" then
		body = DARK
	else
		body = zoneColor
	end
	local tint = item.zoneTint
	if tint ~= nil and tint > 0 then
		body = body:Lerp(zoneColor, math.clamp(tint, 0, 1))
	end
	return body
end

local function finish(part: BasePart, item: Recipes.Piece, zoneColor: Color3)
	local material = MATERIALS[item.material]
	part.Name = item.name
	part.Anchored = true
	part.Locked = true
	part.Size = Vector3.new(item.size[1], item.size[2], item.size[3])
	part.Color = colorOf(item, zoneColor)
	part.Material = if material ~= nil then material else Enum.Material.Metal
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	local rotation = item.rotation
	local rx = if rotation ~= nil and rotation[1] ~= nil then math.rad(rotation[1]) else 0
	local ry = if rotation ~= nil and rotation[2] ~= nil then math.rad(rotation[2]) else 0
	local rz = if rotation ~= nil and rotation[3] ~= nil then math.rad(rotation[3]) else 0
	local offset = item.offset
	part.CFrame = CFrame.new(offset[1], offset[2], offset[3]) * CFrame.Angles(rx, ry, rz)
end

local function build(recipe: Recipes.Recipe, zoneColor: Color3): Model
	local model = Instance.new("Model")
	model.Name = recipe.id
	local primary: BasePart? = nil
	for _, item in recipe.pieces do
		local part: BasePart
		if item.shape == "Wedge" then
			part = Instance.new("WedgePart")
		else
			local block = Instance.new("Part")
			if item.shape == "Cylinder" then
				block.Shape = Enum.PartType.Cylinder
			elseif item.shape == "Ball" then
				block.Shape = Enum.PartType.Ball
			end
			part = block
		end
		finish(part, item, zoneColor)
		part.Parent = model
		if primary == nil then
			primary = part
		end
	end
	model.PrimaryPart = primary
	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

function DropModels.pool(): Pool
	return {
		idle = {},
	}
end

function DropModels.acquire(pool: Pool, recipe: Recipes.Recipe, zoneColor: Color3): Model
	local waiting = pool.idle[recipe.id]
	if waiting ~= nil then
		local reused = table.remove(waiting)
		if reused ~= nil then
			return reused
		end
	end
	return build(recipe, zoneColor)
end

function DropModels.release(pool: Pool, model: Model)
	model.Parent = nil
	local waiting = pool.idle[model.Name]
	if waiting == nil then
		waiting = {}
		pool.idle[model.Name] = waiting
	end
	if #waiting >= IDLE_CAP then
		model:Destroy()
		return
	end
	table.insert(waiting, model)
end

function DropModels.destroyPool(pool: Pool)
	for _, waiting in pool.idle do
		for _, model in waiting do
			model:Destroy()
		end
	end
	table.clear(pool.idle)
end

function DropModels.pivotTo(model: Model, position: Vector3)
	model:PivotTo(CFrame.new(position))
end

return DropModels
