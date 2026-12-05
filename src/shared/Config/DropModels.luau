--!strict
-- Drop shapes for each press. Numbers match docs/DROP_VISUALS.md.
-- Plain data only, so lune can load this module. The server builder is src/server/DropModels.luau.

local DropModels = {}

export type Shape = "Block" | "Cylinder" | "Ball" | "Wedge"
export type Material = "SmoothPlastic" | "Metal" | "DiamondPlate" | "CorrodedMetal" | "Neon"
export type ColorSpec = { number } | "zone" | "dark"

export type Piece = {
	name: string,
	shape: Shape,
	size: { number },
	offset: { number },
	rotation: { number }?,
	color: ColorSpec,
	material: Material,
	zoneTint: number?,
}

export type Recipe = {
	id: string,
	pivotDrop: number,
	pieces: { Piece },
}

local function piece(
	name: string,
	shape: Shape,
	sx: number,
	sy: number,
	sz: number,
	ox: number,
	oy: number,
	oz: number,
	color: ColorSpec,
	material: Material,
	rotation: { number }?,
	zoneTint: number?
): Piece
	local item: Piece = {
		name = name,
		shape = shape,
		size = { sx, sy, sz },
		offset = { ox, oy, oz },
		color = color,
		material = material,
	}
	if rotation ~= nil then
		item.rotation = rotation
	end
	if zoneTint ~= nil then
		item.zoneTint = zoneTint
	end
	return item
end

local function make(id: string, pieces: { Piece }): Recipe
	return {
		id = id,
		pivotDrop = 0.65,
		pieces = pieces,
	}
end

local fallback: Recipe = make("fallback", {
	piece("Cube", "Block", 1.3, 1.3, 1.3, 0, 0, 0, "zone", "Neon", nil, nil),
})

local list: { Recipe } = {
	make("slag-press", {
		piece("Bloom", "Block", 1.10, 0.72, 1.05, 0, -0.29, 0, { 90, 62, 48 }, "CorrodedMetal", nil, nil),
		piece("Lump", "Ball", 0.40, 0.30, 0.36, 0.28, -0.05, 0.22, { 68, 46, 36 }, "CorrodedMetal", nil, nil),
		piece("HotTop", "Block", 0.62, 0.10, 0.55, 0, 0.12, 0, "zone", "Neon", nil, nil),
	}),
	make("bolt-press", {
		piece("Shank", "Cylinder", 0.90, 0.32, 0.32, 0, -0.20, 0, { 186, 194, 204 }, "Metal", { 0, 0, 90 }, nil),
		piece("Head", "Block", 0.62, 0.22, 0.62, 0, 0.36, 0, { 168, 176, 186 }, "Metal", nil, nil),
		piece("HeadTurn", "Block", 0.62, 0.22, 0.62, 0, 0.36, 0, { 168, 176, 186 }, "Metal", { 0, 45, 0 }, nil),
		piece("Ring", "Cylinder", 0.08, 0.50, 0.50, 0, 0.22, 0, "zone", "Neon", { 0, 0, 90 }, nil),
	}),
	make("rivet-press", {
		piece("Shank", "Cylinder", 0.50, 0.34, 0.34, 0, -0.40, 0, { 176, 186, 196 }, "Metal", { 0, 0, 90 }, nil),
		piece("Dome", "Ball", 0.70, 0.48, 0.70, 0, 0.02, 0, { 184, 122, 74 }, "Metal", nil, nil),
		piece("Tail", "Cylinder", 0.10, 0.48, 0.48, 0, -0.60, 0, "zone", "Neon", { 0, 0, 90 }, nil),
	}),
	make("plate-press", {
		piece("Slab", "Block", 1.15, 0.22, 1.45, 0, -0.54, 0, { 168, 176, 188 }, "DiamondPlate", nil, nil),
		piece("Rib", "Block", 0.16, 0.12, 1.20, 0, -0.37, 0, { 148, 156, 168 }, "Metal", nil, nil),
		piece("Edge", "Block", 1.15, 0.10, 0.08, 0, -0.50, 0.68, "zone", "Neon", nil, nil),
	}),
	make("ingot-press", {
		piece("Body", "Block", 0.80, 0.50, 1.05, 0, -0.40, 0, { 142, 98, 62 }, "CorrodedMetal", nil, nil),
		piece("Nose", "Wedge", 0.80, 0.50, 0.38, 0, -0.40, 0.715, { 142, 98, 62 }, "CorrodedMetal", nil, nil),
		piece(
			"Tail",
			"Wedge",
			0.80,
			0.50,
			0.38,
			0,
			-0.40,
			-0.715,
			{ 142, 98, 62 },
			"CorrodedMetal",
			{ 0, 180, 0 },
			nil
		),
		piece("Cap", "Block", 0.46, 0.08, 0.62, 0, -0.11, 0, "zone", "Neon", nil, nil),
	}),
	make("billet-press", {
		piece("Bar", "Block", 0.52, 0.52, 1.90, 0, -0.39, 0, { 150, 158, 170 }, "Metal", nil, nil),
		piece("HotEnd", "Block", 0.52, 0.52, 0.08, 0, -0.39, 0.91, "zone", "Neon", nil, nil),
		piece("ColdEnd", "Block", 0.52, 0.52, 0.08, 0, -0.39, -0.91, { 96, 102, 112 }, "Metal", nil, nil),
	}),
	make("nail-press", {
		piece("Shank", "Cylinder", 1.22, 0.16, 0.16, 0, -0.45, -0.03, { 190, 196, 204 }, "Metal", { 0, 90, 0 }, nil),
		piece("Head", "Cylinder", 0.10, 0.40, 0.40, 0, -0.45, -0.62, "zone", "Neon", { 0, 90, 0 }, nil),
		piece("Point", "Wedge", 0.16, 0.16, 0.36, 0, -0.45, 0.76, { 190, 196, 204 }, "Metal", nil, nil),
	}),
	make("washer-press", {
		piece("Disc", "Cylinder", 0.16, 0.95, 0.95, 0, -0.57, 0, { 186, 194, 204 }, "Metal", { 0, 0, 90 }, nil),
		piece("Bore", "Cylinder", 0.20, 0.32, 0.32, 0, -0.55, 0, "dark", "Metal", { 0, 0, 90 }, nil),
		piece("Rim", "Cylinder", 0.06, 0.98, 0.98, 0, -0.50, 0, "zone", "Neon", { 0, 0, 90 }, nil),
	}),
	make("bracket-press", {
		piece("Foot", "Block", 0.80, 0.14, 0.70, 0, -0.58, 0.18, { 176, 184, 194 }, "DiamondPlate", nil, nil),
		piece("Back", "Block", 0.80, 0.70, 0.14, 0, -0.30, -0.17, { 176, 184, 194 }, "Metal", nil, 0.35),
		piece("Gusset", "Wedge", 0.28, 0.42, 0.42, 0, -0.44, 0.06, { 150, 158, 170 }, "Metal", nil, nil),
	}),
	make("gear-press", {
		piece("Hub", "Cylinder", 0.28, 0.72, 0.72, 0, -0.51, 0, "zone", "Metal", { 0, 0, 90 }, nil),
		piece("Tooth", "Block", 0.22, 0.28, 0.22, 0.44, -0.51, 0, { 168, 176, 186 }, "Metal", nil, nil),
		piece("Tooth", "Block", 0.22, 0.28, 0.22, -0.44, -0.51, 0, { 168, 176, 186 }, "Metal", nil, nil),
		piece("Tooth", "Block", 0.22, 0.28, 0.22, 0, -0.51, 0.44, { 168, 176, 186 }, "Metal", nil, nil),
		piece("Tooth", "Block", 0.22, 0.28, 0.22, 0, -0.51, -0.44, { 168, 176, 186 }, "Metal", nil, nil),
	}),
	make("rail-press", {
		piece("Foot", "Block", 0.72, 0.12, 2.05, 0, -0.59, 0, { 96, 102, 112 }, "Metal", nil, nil),
		piece("Web", "Block", 0.16, 0.36, 2.05, 0, -0.35, 0, { 110, 116, 126 }, "Metal", nil, nil),
		piece("Head", "Block", 0.36, 0.18, 2.05, 0, -0.08, 0, { 128, 134, 144 }, "Metal", nil, nil),
		piece("Cut", "Block", 0.36, 0.18, 0.06, 0, -0.08, 0.99, "zone", "Neon", nil, nil),
	}),
	make("beam-press", {
		piece("Flange", "Block", 0.82, 0.12, 1.85, 0, -0.59, 0, { 132, 140, 152 }, "Metal", nil, nil),
		piece("Web", "Block", 0.16, 0.46, 1.85, 0, -0.30, 0, { 132, 140, 152 }, "Metal", nil, nil),
		piece("Flange", "Block", 0.82, 0.12, 1.85, 0, -0.01, 0, { 132, 140, 152 }, "Metal", nil, 0.45),
	}),
	make("sheet-press", {
		piece("Panel", "Block", 1.20, 0.08, 1.90, 0, -0.61, 0, { 198, 206, 216 }, "SmoothPlastic", nil, nil),
		piece("Curl", "Cylinder", 1.70, 0.18, 0.18, 0.50, -0.56, 0, { 180, 188, 198 }, "Metal", { 0, 90, 0 }, nil),
		piece("Lip", "Block", 0.08, 0.08, 1.70, -0.56, -0.61, 0, "zone", "Neon", nil, nil),
	}),
	make("pipe-press", {
		piece("Wall", "Cylinder", 1.85, 0.52, 0.52, 0, -0.39, 0, { 120, 148, 168 }, "Metal", { 0, 90, 0 }, nil),
		piece("Bore", "Cylinder", 2.00, 0.26, 0.26, 0, -0.39, 0, "dark", "Metal", { 0, 90, 0 }, nil),
		piece("Rim", "Cylinder", 0.08, 0.52, 0.52, 0, -0.39, 0.90, "zone", "Neon", { 0, 90, 0 }, nil),
	}),
	make("axle-press", {
		piece("Shaft", "Cylinder", 1.70, 0.26, 0.26, 0, -0.52, 0, { 186, 192, 200 }, "Metal", { 0, 90, 0 }, nil),
		piece("Collar", "Cylinder", 0.22, 0.42, 0.42, 0, -0.44, -0.62, { 186, 192, 200 }, "Metal", { 0, 90, 0 }, 0.40),
		piece("Collar", "Cylinder", 0.22, 0.42, 0.42, 0, -0.44, 0.62, { 186, 192, 200 }, "Metal", { 0, 90, 0 }, 0.40),
	}),
	make("sprocket-press", {
		piece("Hub", "Cylinder", 0.18, 0.78, 0.78, 0, -0.56, 0, "zone", "Metal", { 0, 0, 90 }, nil),
		piece("Bore", "Cylinder", 0.22, 0.28, 0.28, 0, -0.54, 0, "dark", "Metal", { 0, 0, 90 }, nil),
		piece("Tooth", "Block", 0.16, 0.18, 0.16, 0.46, -0.56, 0, { 70, 74, 82 }, "Metal", nil, nil),
		piece("Tooth", "Block", 0.16, 0.18, 0.16, -0.46, -0.56, 0, { 70, 74, 82 }, "Metal", nil, nil),
		piece("Tooth", "Block", 0.16, 0.18, 0.16, 0, -0.56, 0.46, { 70, 74, 82 }, "Metal", nil, nil),
		piece("Tooth", "Block", 0.16, 0.18, 0.16, 0, -0.56, -0.46, { 70, 74, 82 }, "Metal", nil, nil),
	}),
	make("anvil-press", {
		piece("Base", "Block", 0.85, 0.22, 0.72, 0, -0.54, -0.08, { 54, 56, 64 }, "Metal", nil, nil),
		piece("Waist", "Block", 0.32, 0.18, 0.36, 0, -0.34, -0.08, { 70, 72, 80 }, "Metal", nil, nil),
		piece("Face", "Block", 0.46, 0.16, 0.78, 0, -0.17, 0.08, { 90, 94, 102 }, "Metal", nil, 0.30),
		piece("Horn", "Wedge", 0.22, 0.16, 0.48, 0, -0.17, 0.70, { 70, 72, 80 }, "Metal", nil, nil),
	}),
	make("armor-press", {
		piece("Slab", "Block", 1.15, 0.42, 1.45, 0, -0.44, 0, { 72, 78, 70 }, "DiamondPlate", nil, nil),
		piece("Spine", "Block", 0.22, 0.16, 1.20, 0, -0.15, 0, "zone", "Neon", nil, nil),
		piece("Lip", "Wedge", 1.15, 0.20, 0.28, 0, -0.33, 0.82, { 58, 64, 56 }, "Metal", { 0, 180, 0 }, nil),
	}),
	make("turbine-press", {
		piece("Disc", "Cylinder", 0.18, 0.62, 0.62, 0, -0.56, 0, { 150, 170, 188 }, "Metal", { 0, 0, 90 }, nil),
		piece("Blade", "Block", 0.10, 0.14, 0.36, 0, -0.42, 0.40, { 186, 198, 210 }, "SmoothPlastic", nil, nil),
		piece("Blade", "Block", 0.10, 0.14, 0.36, 0, -0.42, -0.40, { 186, 198, 210 }, "SmoothPlastic", nil, nil),
		piece("Blade", "Block", 0.36, 0.14, 0.10, 0.40, -0.42, 0, { 186, 198, 210 }, "SmoothPlastic", nil, nil),
		piece("Blade", "Block", 0.36, 0.14, 0.10, -0.40, -0.42, 0, { 186, 198, 210 }, "SmoothPlastic", nil, nil),
		piece("Cap", "Cylinder", 0.16, 0.22, 0.22, 0, -0.39, 0, "zone", "Neon", { 0, 0, 90 }, nil),
	}),
	make("piston-press", {
		piece("Skirt", "Cylinder", 0.62, 0.58, 0.58, 0, -0.34, 0, { 188, 192, 196 }, "Metal", { 0, 0, 90 }, nil),
		piece("Crown", "Cylinder", 0.14, 0.64, 0.64, 0, 0.04, 0, "zone", "Neon", { 0, 0, 90 }, nil),
		piece("Rod", "Cylinder", 0.50, 0.18, 0.18, 0, 0.36, 0, { 160, 164, 170 }, "Metal", { 0, 0, 90 }, nil),
	}),
	make("chassis-press", {
		piece("Rail", "Block", 0.14, 0.20, 2.05, -0.36, -0.55, 0, { 40, 44, 52 }, "Metal", nil, nil),
		piece("Rail", "Block", 0.14, 0.20, 2.05, 0.36, -0.55, 0, { 40, 44, 52 }, "Metal", nil, nil),
		piece("Cross", "Block", 0.86, 0.12, 0.14, 0, -0.51, 0.62, { 52, 56, 64 }, "Metal", nil, nil),
		piece("Cross", "Block", 0.86, 0.12, 0.14, 0, -0.51, -0.62, { 52, 56, 64 }, "Metal", nil, nil),
		piece("Pan", "Block", 0.58, 0.06, 1.05, 0, -0.42, 0, { 40, 44, 52 }, "SmoothPlastic", nil, 0.30),
	}),
	make("crown-press", {
		piece("Disc", "Cylinder", 0.16, 0.88, 0.88, 0, -0.57, 0, { 196, 154, 72 }, "Metal", { 0, 0, 90 }, nil),
		piece("Tooth", "Block", 0.18, 0.32, 0.18, 0.32, -0.33, 0, { 176, 136, 58 }, "Metal", nil, nil),
		piece("Tooth", "Block", 0.18, 0.32, 0.18, -0.32, -0.33, 0, { 176, 136, 58 }, "Metal", nil, nil),
		piece("Tooth", "Block", 0.18, 0.32, 0.18, 0, -0.33, 0.32, { 176, 136, 58 }, "Metal", nil, nil),
		piece("Tooth", "Block", 0.18, 0.32, 0.18, 0, -0.33, -0.32, { 176, 136, 58 }, "Metal", nil, nil),
		piece("Hub", "Cylinder", 0.22, 0.26, 0.26, 0, -0.46, 0, "zone", "Neon", { 0, 0, 90 }, nil),
	}),
	make("girder-press", {
		piece("Flange", "Block", 0.68, 0.14, 2.15, 0, -0.58, 0, { 88, 92, 98 }, "CorrodedMetal", nil, nil),
		piece("Web", "Block", 0.18, 0.62, 2.15, 0, -0.20, 0, { 88, 92, 98 }, "CorrodedMetal", nil, nil),
		piece("Flange", "Block", 0.68, 0.14, 2.15, 0, 0.18, 0, { 104, 108, 114 }, "CorrodedMetal", nil, nil),
		piece("Rivet", "Ball", 0.14, 0.14, 0.14, 0.12, -0.20, 0.55, "zone", "Neon", nil, nil),
		piece("Rivet", "Ball", 0.14, 0.14, 0.14, 0.12, -0.20, -0.55, "zone", "Neon", nil, nil),
	}),
	make("coil-press", {
		piece("Roll", "Cylinder", 0.62, 0.88, 0.88, 0, -0.21, 0, { 166, 112, 64 }, "CorrodedMetal", { 0, 90, 0 }, nil),
		piece("Bore", "Cylinder", 0.74, 0.28, 0.28, 0, -0.21, 0, "dark", "Metal", { 0, 90, 0 }, nil),
		piece("Strap", "Block", 0.96, 0.10, 0.16, 0, 0.23, 0, "zone", "Metal", nil, nil),
	}),
	make("hull-press", {
		piece("Plate", "Block", 1.18, 0.14, 1.40, 0, -0.58, -0.15, { 140, 56, 48 }, "Metal", nil, nil),
		piece("Camber", "Wedge", 1.18, 0.32, 0.55, 0, -0.35, 0.78, { 120, 48, 42 }, "Metal", nil, nil),
		piece("Seam", "Block", 0.10, 0.10, 1.20, 0, -0.46, -0.15, "zone", "Neon", nil, nil),
	}),
	make("keel-press", {
		piece("Shoe", "Block", 0.55, 0.20, 2.10, 0, -0.55, 0, { 62, 70, 78 }, "Metal", nil, nil),
		piece("Stem", "Block", 0.26, 0.50, 2.10, 0, -0.20, 0, { 78, 86, 96 }, "Metal", nil, nil),
		piece("Frame", "Block", 0.26, 0.28, 0.16, 0, 0.19, 0, { 78, 86, 96 }, "Metal", nil, 0.50),
	}),
	make("die-press", {
		piece("Body", "Block", 0.88, 0.70, 0.88, 0, -0.30, 0, { 204, 176, 96 }, "Metal", nil, nil),
		piece("Cavity", "Block", 0.36, 0.10, 0.36, 0, 0.10, 0, "dark", "Metal", nil, nil),
		piece("Pin", "Cylinder", 0.32, 0.12, 0.12, 0.26, 0.21, 0.26, "zone", "Neon", { 0, 0, 90 }, nil),
		piece("Pin", "Cylinder", 0.32, 0.12, 0.12, -0.26, 0.21, -0.26, "zone", "Neon", { 0, 0, 90 }, nil),
	}),
	make("mandrel-press", {
		piece("Bar", "Cylinder", 1.45, 0.30, 0.30, 0, -0.50, -0.20, { 210, 214, 220 }, "Metal", { 0, 90, 0 }, nil),
		piece("Collar", "Cylinder", 0.16, 0.46, 0.46, 0, -0.42, -0.82, { 180, 186, 194 }, "Metal", { 0, 90, 0 }, nil),
		piece("Nose", "Cylinder", 0.40, 0.18, 0.18, 0, -0.56, 0.72, { 210, 214, 220 }, "Metal", { 0, 90, 0 }, nil),
		piece("Tip", "Ball", 0.16, 0.16, 0.16, 0, -0.56, 0.98, "zone", "Neon", nil, nil),
	}),
	make("trunnion-press", {
		piece("Body", "Block", 0.62, 0.50, 0.55, 0, -0.40, 0, { 96, 108, 118 }, "Metal", nil, nil),
		piece("Pin", "Cylinder", 0.40, 0.26, 0.26, 0.42, -0.28, 0, "zone", "Metal", nil, nil),
		piece("Pin", "Cylinder", 0.40, 0.26, 0.26, -0.42, -0.28, 0, "zone", "Metal", nil, nil),
	}),
	make("keystone-press", {
		piece("Foot", "Block", 0.42, 0.24, 0.50, 0, -0.53, 0, { 224, 196, 140 }, "Metal", nil, nil),
		piece("Mid", "Block", 0.64, 0.24, 0.62, 0, -0.29, 0, { 210, 180, 122 }, "Metal", nil, nil),
		piece("Crown", "Block", 0.90, 0.24, 0.74, 0, -0.05, 0, { 196, 164, 104 }, "Metal", nil, nil),
		piece("Boss", "Block", 0.28, 0.16, 0.08, 0, -0.12, 0.40, "zone", "Neon", nil, nil),
	}),
}

local byId: { [string]: Recipe } = {}
for _, entry in list do
	byId[entry.id] = entry
end

local function radians(rotation: { number }?): (number, number, number)
	if rotation == nil then
		return 0, 0, 0
	end
	local rx = rotation[1]
	local ry = rotation[2]
	local rz = rotation[3]
	return math.rad(if rx ~= nil then rx else 0),
		math.rad(if ry ~= nil then ry else 0),
		math.rad(if rz ~= nil then rz else 0)
end

local function rotate(rx: number, ry: number, rz: number, x: number, y: number, z: number): (number, number, number)
	local cx, sx = math.cos(rx), math.sin(rx)
	local y1 = y * cx - z * sx
	local z1 = y * sx + z * cx
	local cy, sy = math.cos(ry), math.sin(ry)
	local x2 = x * cy + z1 * sy
	local z2 = -x * sy + z1 * cy
	local cz, sz = math.cos(rz), math.sin(rz)
	return x2 * cz - y1 * sz, x2 * sz + y1 * cz, z2
end

function DropModels.ids(): { string }
	local ids: { string } = {}
	for _, entry in list do
		table.insert(ids, entry.id)
	end
	return ids
end

function DropModels.fallback(): Recipe
	return fallback
end

function DropModels.get(id: string): Recipe
	local found = byId[id]
	if found == nil then
		return fallback
	end
	return found
end

function DropModels.extent(recipe: Recipe): (number, number, number, number, number, number)
	local minX = math.huge
	local maxX = -math.huge
	local minY = math.huge
	local maxY = -math.huge
	local minZ = math.huge
	local maxZ = -math.huge

	local function cover(x: number, y: number, z: number)
		minX = math.min(minX, x)
		maxX = math.max(maxX, x)
		minY = math.min(minY, y)
		maxY = math.max(maxY, y)
		minZ = math.min(minZ, z)
		maxZ = math.max(maxZ, z)
	end

	for _, item in recipe.pieces do
		local rx, ry, rz = radians(item.rotation)
		local ox, oy, oz = item.offset[1], item.offset[2], item.offset[3]
		local sx, sy, sz = item.size[1], item.size[2], item.size[3]
		if item.shape == "Cylinder" then
			local axisX, axisY, axisZ = rotate(rx, ry, rz, 1, 0, 0)
			local half = sx / 2
			local radius = math.max(sy, sz) / 2
			local function span(component: number): number
				return math.abs(component) * half + radius * math.sqrt(math.max(0, 1 - component * component))
			end
			cover(ox - span(axisX), oy - span(axisY), oz - span(axisZ))
			cover(ox + span(axisX), oy + span(axisY), oz + span(axisZ))
		else
			local hx, hy, hz = sx / 2, sy / 2, sz / 2
			for _, cornerX in { -hx, hx } do
				for _, cornerY in { -hy, hy } do
					for _, cornerZ in { -hz, hz } do
						local x, y, z = rotate(rx, ry, rz, cornerX, cornerY, cornerZ)
						cover(ox + x, oy + y, oz + z)
					end
				end
			end
		end
	end

	if minX == math.huge then
		return 0, 0, 0, 0, 0, 0
	end
	return minX, maxX, minY, maxY, minZ, maxZ
end

return DropModels
