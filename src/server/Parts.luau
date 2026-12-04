--!strict

local Parts = {}

export type Options = {
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	canCollide: boolean?,
	canTouch: boolean?,
	canQuery: boolean?,
	transparency: number?,
	shape: Enum.PartType?,
	castShadow: boolean?,
}

function Parts.create(options: Options): Part
	local part = Instance.new("Part")
	part.Name = options.name
	part.Anchored = true
	part.Locked = true
	part.Size = options.size
	part.Position = options.position
	part.Color = options.color
	part.Material = options.material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = if options.canCollide ~= nil then options.canCollide else true
	part.CanTouch = if options.canTouch ~= nil then options.canTouch else false
	part.CanQuery = if options.canQuery ~= nil then options.canQuery else true
	part.CastShadow = if options.castShadow ~= nil then options.castShadow else true
	if options.transparency ~= nil then
		part.Transparency = options.transparency
	end
	if options.shape ~= nil then
		part.Shape = options.shape
	end
	part.Parent = options.parent
	return part
end

return Parts
